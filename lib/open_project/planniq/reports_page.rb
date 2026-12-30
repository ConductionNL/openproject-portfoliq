# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Reports (change reports): the dashboards a person sees in tabs and a searchable switcher, and the figures of
    # their widgets from OpenProject's work packages, journals, sprints and time entries. A dashboard of a project
    # shows that project and what is under it; any other shows every project the person can see. The rules
    # are in Reports. Needs Rails.
    module ReportsPage
      MILESTONES = 8

      class << self
        def list(user, query:)
          starred = Preferences.read(user, :planniq_starred)
          all = ::Planniq::Dashboard.where(area: "reports").visible_to(user).includes(:project, :user).order(:name).to_a.map do |d|
            { record: d, name: d.name, mine: d.user_id == user.id, starred: starred.include?(d.id) }
          end
          { all:, shown: Reports.search(all, query), query: }
        end

        # The dashboard to open: the asked one, else a starred one, else the one with the most reports.
        def pick(list, id)
          item = list[:all].find { |d| d[:record].id.to_s == id.to_s } || list[:shown].find { |d| d[:starred] } ||
                 list[:shown].max_by { |d| d[:record].layout.length }
          item&.dig(:record)
        end

        def scope_ids(dashboard, user)
          if dashboard.project
            [dashboard.project.id] + dashboard.project.descendants.where(active: true).pluck(:id)
          else
            ::Project.visible(user).active.ids
          end
        end

        # { key => data } of the dashboard's widgets.
        def data(dashboard, user)
          ids = ::Project.visible(user).where(id: scope_ids(dashboard, user)).ids
          weeks = Reports.weeks
          Reports.normalise(dashboard.layout).to_h do |w|
            [w["key"], load(w["key"], ids, user, weeks)]
          rescue StandardError => e
            Rails.logger.error("[openproject-planniq] Report widget #{w['key']}: #{e.class}: #{e.message}")
            [w["key"], { error: true }]
          end
        end

        # Figures the sparkle shows: no advice, only what the data says.
        def insights(user)
          finances = MoneyPages.finances(user)
          over = finances[:lines].count { |l| l[:state] == :red }
          open = ::WorkPackage.visible(user).joins(:status).where(statuses: { is_closed: false })
          late = open.where(due_date: ...Date.today).count
          [{ value: over.to_s, label: I18n.t("planniq.reports.insights.over_budget") },
           { value: late.to_s, label: I18n.t("planniq.reports.insights.overdue") },
           { value: open.count.to_s, label: I18n.t("planniq.reports.insights.open") }]
        end

        private

        def load(key, ids, user, weeks)
          case key
          when "cumulative_flow" then { weeks: Reports.cumulative_flow(status_changes(ids, user, weeks.first), weeks), order: flow_order }
          when "velocity" then velocity(ids)
          when "pi_predictability" then predictability(ids, user)
          when "burn_up" then { weeks: Reports.burn_up(points_items(ids, user), weeks) }
          when "status"
            { rows: ::WorkPackage.visible(user).where(project_id: ids).joins(:status).where(statuses: { is_closed: false })
                                 .group("statuses.name").count.sort_by { |_, n| -n } }
          when "earned_value" then earned_value(ids, user)
          when "budget_burn" then { rows: money_lines(ids, user).select { |l| l[:budget].positive? } }
          when "cost_by_type"
            entries = ::TimeEntry.where(project_id: ids).includes(:activity).map { |e| { type: e.activity&.name, hours: e.hours, cost: e.costs&.to_f&.positive? ? e.costs.to_f : nil } }
            { rows: Reports.cost_by_type(entries, MoneyPages.rate) }
          when "team_cost" then { rows: FinanceDashboard.teams(money_lines(ids, user)) }
          when "milestone_trend" then { rows: Reports.milestone_trend(milestones(ids, user)).first(MILESTONES) }
          when "created_resolved" then { weeks: Reports.created_resolved(work_items(ids, user), weeks) }
          when "cycle_time" then { rows: cycle_times(ids, user, weeks.first) }
          when "overdue" then overdue(ids, user)
          when "dora" then {}
          end
        end

        # A milestone's first date comes from its journals, so the baseline is what was really planned first.
        def milestones(ids, user)
          items = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { is_milestone: true }).includes(:project).to_a
          dates = ::Journal.where(journable_type: "WorkPackage", journable_id: items.map(&:id), data_type: "Journal::WorkPackageJournal")
                           .joins("JOIN work_package_journals wpj ON wpj.id = journals.data_id")
                           .order(:version).pluck(:journable_id, "wpj.due_date").group_by(&:first)
          items.map do |wp|
            history = dates.fetch(wp.id, []).map(&:last).compact
            { wp:, name: wp.subject, project: wp.project&.name, baseline: history.first, now: wp.due_date, moves: history.each_cons(2).count { |a, b| a != b } }
          end
        end

        # Done at the bottom, new on top, as OpReports stacks them.
        def flow_order = ::Status.where(is_closed: true).pluck(:name) + ["In review", "In development"]

        def money_lines(ids, user) = MoneyPages.finances(user)[:lines].select { |l| ids.include?(l[:id]) }

        def work_items(ids, user)
          wps = ::WorkPackage.visible(user).where(project_id: ids).includes(:status).to_a
          closed = closed_dates(wps.select { |wp| wp.status&.is_closed }.map(&:id))
          wps.map { |wp| { created: wp.created_at.to_date, closed: closed[wp.id] } }
        end

        def cycle_times(ids, user, since)
          types = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).pluck(:id, "types.name").to_h
          changes = status_changes(ids, user, since).map { |c| c.merge(type: types[c[:id]]) }
          Reports.cycle_times(changes, start: "In development", ends: ::Status.where(is_closed: true).pluck(:name))
        end

        def overdue(ids, user)
          late = ::WorkPackage.visible(user).where(project_id: ids, due_date: ...Date.today).joins(:status)
                              .where(statuses: { is_closed: false }).includes(:project).to_a
          rows = late.group_by(&:project).map { |project, list| { project:, count: list.length, oldest: list.map(&:due_date).min } }
          { rows: rows.sort_by { |r| -r[:count] } }
        end

        def predictability(ids, user)
          trains = ::Project.where(id: ids).select { |p| Attributes.kind_of(p) == :release_train }
          { rows: trains.filter_map do |train|
            objectives = PiPages.train_objectives(train, user)
            percent = Pi.predictability(objectives)
            { train: train.name, percent: } if percent
          end }
        end

        # Every status change of the work items in scope since a day, and where each stood before it.
        def status_changes(ids, user, since)
          wp_ids = ::WorkPackage.visible(user).where(project_id: ids).pluck(:id)
          return [] if wp_ids.empty?

          names = ::Status.pluck(:id, :name).to_h
          ::Journal.where(journable_type: "WorkPackage", journable_id: wp_ids, data_type: "Journal::WorkPackageJournal")
                   .joins("JOIN work_package_journals wpj ON wpj.id = journals.data_id")
                   .where("journals.created_at >= ?", since - 365)
                   .pluck("journals.journable_id", "journals.created_at", "wpj.status_id")
                   .map { |id, at, status| { id:, at: at.to_date, status: names[status] } }
        end

        # Per Scrum team the points done in its last four sprints, what is planned in the next, and the average.
        def velocity(ids)
          sprints = ::Sprint.where(project_id: ids, status: "completed").where.not(finish_date: nil).order(:finish_date).includes(:project).to_a
          points = ::WorkPackage.where(sprint_id: sprints.map(&:id)).joins(:status).where(statuses: { is_closed: true }).group(:sprint_id).sum(:story_points)
          { teams: sprints.group_by(&:project).map do |project, list|
            recent = list.last(4)
            done = recent.map { |s| points[s.id].to_i }
            following = ::Sprint.for_project(project).not_completed.order_by_date.first
            { team: project.name, project:, done:, sprints: recent.map(&:name), following: following&.name, average: Agile.velocity(done),
              planned: following ? ::WorkPackage.where(sprint_id: following.id).sum(:story_points).to_i : nil }
          end }
        end

        def points_items(ids, user)
          wps = ::WorkPackage.visible(user).where(project_id: ids).where.not(story_points: nil).includes(:status).to_a
          closed = closed_dates(wps.select { |wp| wp.status&.is_closed }.map(&:id))
          wps.map { |wp| { points: wp.story_points, created: wp.created_at.to_date, closed: closed[wp.id] } }
        end

        def closed_dates(ids)
          return {} if ids.empty?

          ::Journal.where(journable_type: "WorkPackage", journable_id: ids, data_type: "Journal::WorkPackageJournal")
                   .joins("JOIN work_package_journals wpj ON wpj.id = journals.data_id").where(wpj: { status_id: ::Status.where(is_closed: true).ids })
                   .group(:journable_id).minimum(:created_at).transform_values(&:to_date)
        end

        def earned_value(ids, user)
          lines = money_lines(ids, user)
          ev = lines.sum { |l| l[:value][:ev].to_f }
          pv = lines.sum { |l| l[:value][:pv].to_f }
          ac = lines.sum { |l| l[:spent].to_f }
          { budget: lines.sum { |l| l[:budget] }, ev:, pv:, ac:, spi: Money.ratio(ev, pv), cpi: Money.ratio(ev, ac), count: lines.length, lines: }
        end
      end
    end
  end
end
