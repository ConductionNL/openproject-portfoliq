# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Reports (change reports): the dashboards a person sees in tabs and a searchable switcher, and the figures of
    # their widgets from OpenProject's work packages, journals, sprints and time entries. A dashboard of a project
    # shows that project and what is under it; any other shows every project the person can see. The rules
    # are in Reports. Needs Rails.
    module ReportsPage
      class << self
        def list(user, tab:, query:)
          all = ::Planniq::Dashboard.visible_to(user).includes(:project, :user).order(:name).to_a.map do |d|
            { record: d, name: d.name, kind: Reports.kind(d.layout), mine: d.user_id == user.id }
          end
          shown = case tab
                  when "mine" then all.select { |d| d[:mine] }
                  when "all" then all
                  else all.select { |d| d[:kind] == tab }
                  end
          { all:, shown: Reports.search(shown, query), query: }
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
          when "cumulative_flow" then { weeks: Reports.cumulative_flow(status_changes(ids, user, weeks.first), weeks) }
          when "velocity" then velocity(ids)
          when "burn_up" then { weeks: Reports.burn_up(points_items(ids, user), weeks) }
          when "status"
            { rows: ::WorkPackage.visible(user).where(project_id: ids).joins(:status).where(statuses: { is_closed: false })
                                 .group("statuses.name").count.sort_by { |_, n| -n } }
          when "earned_value" then earned_value(ids, user)
          when "cost_by_type"
            entries = ::TimeEntry.where(project_id: ids).includes(:activity).map { |e| { type: e.activity&.name, hours: e.hours, cost: e.costs&.to_f&.positive? ? e.costs.to_f : nil } }
            { rows: Reports.cost_by_type(entries, MoneyPages.rate) }
          when "dora" then {}
          end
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

        def velocity(ids)
          sprints = ::Sprint.where(project_id: ids, status: "completed").where.not(finish_date: nil).order(:finish_date).last(8)
          points = ::WorkPackage.where(sprint_id: sprints.map(&:id)).joins(:status).where(statuses: { is_closed: true }).group(:sprint_id).sum(:story_points)
          rows = sprints.map { |s| { name: "#{s.project.name} · #{s.name}", done: points[s.id].to_i } }
          { rows:, average: Agile.velocity(rows.map { |r| r[:done] }) }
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
          lines = MoneyPages.finances(user)[:lines].select { |l| ids.include?(l[:id]) }
          ev = lines.sum { |l| l[:value][:ev].to_f }
          pv = lines.sum { |l| l[:value][:pv].to_f }
          ac = lines.sum { |l| l[:spent].to_f }
          { budget: lines.sum { |l| l[:budget] }, ev:, pv:, ac:, spi: Money.ratio(ev, pv), cpi: Money.ratio(ev, ac), count: lines.length }
        end
      end
    end
  end
end
