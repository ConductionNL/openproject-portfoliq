# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # What Reports shows next to the dashboard's widgets (OpReports, 8 November 2026): the headline figures of every tab
    # as tiles, and the sections of All (per portfolio, needs attention), Projects (status per project), Hours (per project,
    # per person) and Risks and issues (highest risks, logs per project). Everything comes from the projects the dashboard
    # covers. Needs Rails.
    module ReportsOverview
      Tile = Struct.new(:label, :value, :note, :tone, :share, keyword_init: true)
      LOG_TYPES = { "Risk" => :risks, "Issue" => :issues, "Decision" => :decisions, "Change request" => :changes }.freeze

      class << self
        # { tiles: [Tile], ... } for one tab; the sections of the tab are in the same hash.
        def load(tab, ids, user, today: Date.today)
          base = Base.new(ids, user, today)
          case tab.to_s
          when "all" then { tiles: base.all_tiles, portfolios: base.portfolios, attention: base.attention }
          when "projects" then { tiles: base.project_tiles, projects: base.project_rows }
          when "work" then { tiles: base.work_tiles }
          when "money" then { tiles: base.money_tiles }
          when "hours" then { tiles: base.hours_tiles, by_project: base.hours_by_project, by_person: base.hours_by_person }
          when "agile" then { tiles: base.agile_tiles }
          when "risks" then { tiles: base.risk_tiles, risks: base.top_risks, logs: base.logs_per_project }
          when "delivery" then { tiles: base.delivery_tiles }
          else { tiles: [] }
          end
        end
      end

      # The figures, worked out once per request from the projects of the dashboard.
      class Base
        def initialize(ids, user, today)
          @ids = ids
          @user = user
          @today = today
        end

        def rows
          @rows ||= ProjectRows.build(ProjectRows.load(user: @user, archived: false))[:rows].select { |r| @ids.include?(r[:id]) }
        end

        def projects = rows.reject { |r| %i[scrum_team kanban_team].include?(r[:kind]&.to_sym) }

        def open_work = ::WorkPackage.visible(@user).where(project_id: @ids).joins(:status).where(statuses: { is_closed: false })

        def money = @money ||= MoneyPages.finances(@user)[:lines].select { |l| @ids.include?(l[:id]) }

        def month = @today.beginning_of_month..@today
        def week = (@today - ((@today.wday + 6) % 7))..@today

        def status_count(key) = projects.count { |r| r[:status_key] == key }

        def euro(value) = Money.amount(value)

        def tile(label, value, note, tone = nil, share = nil) = Tile.new(label:, value:, note:, tone:, share:)

        def t(key, **args) = I18n.t("planniq.reports.overview.#{key}", **args)

        # All

        def all_tiles
          on = status_count(:on_track)
          risk = status_count(:at_risk)
          off = status_count(:off_track)
          open = open_work.count
          late = open_work.where(due_date: ...@today).count
          budget = money.sum { |l| l[:budget].to_f }
          spent = money.sum { |l| l[:spent].to_f }
          forecast = money.sum { |l| l[:forecast].to_f }
          logged = ::TimeEntry.where(project_id: @ids, spent_on: month).sum(:hours).to_f
          risks = log_items.count { |wp| wp.type&.name == "Risk" }
          high = log_items.count { |wp| wp.type&.name == "Risk" && rating(wp).to_i >= 15 }
          [tile(t("projects"), projects.length.to_s, t("status_note", on:, risk:, off:), nil, projects.empty? ? 0 : on.fdiv(projects.length)),
           tile(t("open_work"), open.to_s, t("overdue_note", count: late), late.positive? ? :bad : nil, open.zero? ? 0 : 1 - late.fdiv(open)),
           tile(t("budget_spent"), euro(spent), t("budget_note", share: budget.positive? ? (spent * 100 / budget).round : 0, budget: euro(budget), forecast: euro(forecast)),
                budget.positive? && forecast > budget ? :bad : nil, budget.positive? ? spent / budget : 0),
           tile(t("hours_month", month: I18n.l(@today, format: "%B")), t("hours", hours: logged.round), t("people_logged", count: ::TimeEntry.where(project_id: @ids, spent_on: month).distinct.count(:user_id))),
           tile(t("open_risks"), risks.to_s, t("high_note", count: high), high.positive? ? :bad : nil, risks.zero? ? 0 : high.fdiv(risks))]
        end

        # Per portfolio: projects by status, open and overdue work, budget spent and hours this month.
        def portfolios
          open = open_work.group(:project_id).count
          late = open_work.where(due_date: ...@today).group(:project_id).count
          hours = ::TimeEntry.where(project_id: @ids, spent_on: month).group(:project_id).sum(:hours)
          lines = money.index_by { |l| l[:id] }
          rows.group_by { |r| r[:group] }.map do |name, list|
            plain = list.reject { |r| %i[scrum_team kanban_team].include?(r[:kind]&.to_sym) }
            ids = list.map { |r| r[:id] }
            { name:, projects: plain.length,
              on: plain.count { |r| r[:status_key] == :on_track }, risk: plain.count { |r| r[:status_key] == :at_risk }, off: plain.count { |r| r[:status_key] == :off_track },
              open: ids.sum { |id| open[id].to_i }, overdue: ids.sum { |id| late[id].to_i },
              budget: ids.sum { |id| lines.dig(id, :budget).to_f }, spent: ids.sum { |id| lines.dig(id, :spent).to_f }, hours: ids.sum { |id| hours[id].to_f }.round }
          end.sort_by { |p| -p[:projects] }
        end

        # What the other tabs flag, most urgent first: off track, over forecast, high risks and the most overdue work.
        def attention
          out = []
          projects.select { |r| r[:status_key] == :off_track }.first(2).each do |r|
            out << { area: :schedule, what: r[:name], detail: t("off_track"), tab: "projects", id: r[:id] }
          end
          money.select { |l| l[:budget].to_f.positive? && l[:forecast].to_f > l[:budget].to_f }.sort_by { |l| l[:budget] - l[:forecast] }.first(2).each do |l|
            out << { area: :budget, what: l[:name], detail: t("over_forecast", forecast: euro(l[:forecast]), budget: euro(l[:budget])), tab: "money", id: l[:id] }
          end
          top_risks.select { |r| r[:rating].to_i >= 15 }.first(2).each do |r|
            out << { area: :risk, what: r[:wp].subject, detail: t("risk_note", rating: r[:rating], project: r[:wp].project&.name), tab: "risks", id: r[:wp].project_id }
          end
          late = open_work.where(due_date: ...@today).group(:project_id).count.max_by { |_, n| n }
          if late
            project = ::Project.find_by(id: late[0])
            out << { area: :work, what: project&.name, detail: t("overdue_note", count: late[1]), tab: "work", id: late[0] } if project
          end
          out
        end

        # Projects

        def project_tiles
          total = projects.length
          soon = ::WorkPackage.visible(@user).where(project_id: @ids).joins(:type).where(types: { is_milestone: true }, due_date: @today..(@today + 30)).count
          [tile(t("on_track"), status_count(:on_track).to_s, t("of_projects", count: total), :good, total.zero? ? 0 : status_count(:on_track).fdiv(total)),
           tile(t("at_risk"), status_count(:at_risk).to_s, t("of_projects", count: total), :warn, total.zero? ? 0 : status_count(:at_risk).fdiv(total)),
           tile(t("off_track_tile"), status_count(:off_track).to_s, t("of_projects", count: total), :bad, total.zero? ? 0 : status_count(:off_track).fdiv(total)),
           tile(t("milestones"), soon.to_s, t("next_30"))]
        end

        def project_rows
          open = open_work.group(:project_id).count
          late = open_work.where(due_date: ...@today).group(:project_id).count
          projects.map { |r| r.merge(open: open[r[:id]].to_i, overdue: late[r[:id]].to_i) }
        end

        # Work items

        def work_tiles
          scope = ::WorkPackage.visible(@user).where(project_id: @ids)
          created = scope.where(created_at: week.first.beginning_of_day..).count
          closed = ::Journal.where(journable_type: "WorkPackage", journable_id: scope.select(:id), created_at: week.first.beginning_of_day..)
                            .joins("JOIN work_package_journals wpj ON wpj.id = journals.data_id").joins("JOIN statuses s ON s.id = wpj.status_id")
                            .where(s: { is_closed: true }).distinct.count(:journable_id)
          late = open_work.where(due_date: ...@today)
          oldest = late.minimum(:due_date)
          [tile(t("open"), open_work.count.to_s, t("across", count: @ids.length)),
           tile(t("created_week"), created.to_s, t("resolved_note", count: closed)),
           tile(t("overdue"), late.count.to_s, oldest ? t("oldest", days: (@today - oldest).to_i) : t("none"), late.exists? ? :bad : :good),
           tile(t("unassigned"), open_work.where(assigned_to_id: nil).count.to_s, t("nobody_on_it"))]
        end

        # Budgets

        def money_tiles
          budget = money.sum { |l| l[:budget].to_f }
          spent = money.sum { |l| l[:spent].to_f }
          forecast = money.sum { |l| l[:forecast].to_f }
          over = money.select { |l| l[:budget].to_f.positive? && l[:forecast].to_f > l[:budget].to_f }
          [tile(t("budget"), euro(budget), t("lines", count: money.length), nil, 1),
           tile(t("spent"), euro(spent), t("of_budget", share: budget.positive? ? (spent * 100 / budget).round : 0), nil, budget.positive? ? spent / budget : 0),
           tile(t("forecast"), euro(forecast), t("of_budget", share: budget.positive? ? (forecast * 100 / budget).round : 0), budget.positive? && forecast > budget ? :bad : nil, budget.positive? ? [forecast / budget, 1].min : 0),
           tile(t("over_forecast_tile"), over.length.to_s, over.first(2).map { |l| l[:name] }.join(", ").presence || t("none"), over.any? ? :bad : :good)]
        end

        # Hours

        def hours_tiles
          month_h = ::TimeEntry.where(project_id: @ids, spent_on: month).sum(:hours).to_f
          week_h = ::TimeEntry.where(project_id: @ids, spent_on: week).sum(:hours).to_f
          people = ::TimeEntry.where(project_id: @ids, spent_on: week).distinct.count(:user_id)
          planned = planned_month
          [tile(t("hours_month", month: I18n.l(@today, format: "%B")), t("hours", hours: month_h.round), t("of_planned", hours: planned.round), nil, planned.positive? ? [month_h / planned, 1].min : 0),
           tile(t("this_week"), t("hours", hours: week_h.round), t("people_logged", count: people)),
           tile(t("per_person"), t("hours", hours: people.zero? ? 0 : (week_h / people).round(1)), t("this_week_note")),
           tile(t("projects_logged"), ::TimeEntry.where(project_id: @ids, spent_on: month).distinct.count(:project_id).to_s, t("of_projects", count: @ids.length))]
        end

        def planned_month
          @planned_month ||= begin
            allocations = ::Planniq::Allocation.where(project_id: @ids).where("to_date IS NULL OR to_date >= ?", month.first)
                                               .map { |a| { project_id: a.project_id, hours: a.hours, from: a.from_date, to: a.to_date } }
            MyHours.spread(allocations, from: month.first, to: @today).values.sum { |day| day.values.sum }
          end
        end

        # [{ project:, logged:, planned: }] this month, most logged first.
        def hours_by_project
          logged = ::TimeEntry.where(project_id: @ids, spent_on: month).group(:project_id).sum(:hours)
          allocations = ::Planniq::Allocation.where(project_id: @ids).where("to_date IS NULL OR to_date >= ?", month.first)
                                             .map { |a| { project_id: a.project_id, hours: a.hours, from: a.from_date, to: a.to_date } }
          planned = MyHours.spread(allocations, from: month.first, to: @today).values.each_with_object(Hash.new(0.0)) { |d, s| d.each { |id, h| s[id] += h } }
          ids = (logged.keys + planned.keys).uniq
          names = ::Project.where(id: ids).pluck(:id, :name).to_h
          ids.map { |id| { project: names[id], id:, logged: logged[id].to_f.round(1), planned: planned[id].to_f.round(1) } }
             .sort_by { |r| -r[:logged] }.first(8)
        end

        # [{ user:, logged:, contract: }] this week, who logged most first.
        def hours_by_person
          logged = ::TimeEntry.where(project_id: @ids, spent_on: week).group(:user_id).sum(:hours)
          users = ::User.where(id: logged.keys).index_by(&:id)
          contracts = ::Planniq::Availability.where(user_id: logged.keys).pluck(:user_id, :contract_hours).to_h
          logged.map { |id, h| { user: users[id], logged: h.to_f.round(1), contract: (contracts[id] || 40).to_f } }
                .select { |r| r[:user] }.sort_by { |r| -r[:logged] }.first(8)
        end

        # Agile

        def agile_tiles
          teams = rows.select { |r| %i[scrum_team kanban_team].include?(r[:kind]&.to_sym) }
          velocities = teams.filter_map { |r| AgilePages.sprints(::Project.find(r[:id]))[:velocity] }
          features = ::WorkPackage.visible(@user).where(project_id: @ids).joins(:type).where(types: { name: %w[Feature Enabler] })
          done = features.joins(:status).where(statuses: { is_closed: true }).count
          review = features.joins(:status).where(statuses: { name: "In review" }).count
          sprint = ::Sprint.where(project_id: teams.map { |r| r[:id] }).where(start_date: ..@today, finish_date: @today..).count
          [tile(t("velocity"), velocities.empty? ? "–" : t("points", count: velocities.sum.round), t("teams", count: velocities.length)),
           tile(t("features_done"), "#{done} / #{features.count}", t("features_note"), nil, features.count.zero? ? 0 : done.fdiv(features.count)),
           tile(t("in_review"), review.to_s, t("waiting_review"), review.positive? ? :warn : nil),
           tile(t("sprints"), sprint.to_s, t("running"))]
        end

        # Risks and issues

        def log_items
          @log_items ||= ::WorkPackage.visible(@user).where(project_id: @ids).joins(:type, :status).where(types: { name: LOG_TYPES.keys }, statuses: { is_closed: false })
                                      .includes(:type, :project, :assigned_to).to_a
        end

        def ratings = @ratings ||= DecidePages.send(:risk_values, log_items.map(&:id), Attributes.read)

        def rating(wp)
          r = ratings[wp.id]
          r && r[:probability] && r[:impact] ? r[:probability] * r[:impact] : nil
        end

        def risk_tiles
          by = log_items.group_by { |wp| LOG_TYPES[wp.type&.name] }
          risks = by[:risks].to_a
          high = risks.count { |wp| rating(wp).to_i >= 15 }
          [tile(t("open_risks"), risks.length.to_s, t("across", count: risks.map(&:project_id).uniq.length)),
           tile(t("high"), high.to_s, t("rating_15"), high.positive? ? :bad : :good, risks.empty? ? 0 : high.fdiv(risks.length)),
           tile(t("issues"), by[:issues].to_a.length.to_s, t("late_note", count: by[:issues].to_a.count { |wp| wp.due_date && wp.due_date < @today }), by[:issues].to_a.any? ? :warn : nil),
           tile(t("decisions"), by[:decisions].to_a.length.to_s, t("changes_note", count: by[:changes].to_a.length))]
        end

        def top_risks
          @top_risks ||= log_items.select { |wp| wp.type&.name == "Risk" }.map { |wp| { wp:, rating: rating(wp) } }
                                  .sort_by { |r| -r[:rating].to_i }.first(8)
        end

        def logs_per_project
          log_items.group_by(&:project).map do |project, list|
            kinds = list.group_by { |wp| LOG_TYPES[wp.type&.name] }
            { project:, risks: kinds[:risks].to_a.length, high: kinds[:risks].to_a.count { |wp| rating(wp).to_i >= 15 },
              issues: kinds[:issues].to_a.length, decisions: kinds[:decisions].to_a.length, changes: kinds[:changes].to_a.length }
          end.sort_by { |r| [-r[:high], -r[:risks]] }
        end

        # Delivery

        def delivery_tiles
          scope = ::WorkPackage.visible(@user).where(project_id: @ids)
          versions = ::Version.where(project_id: @ids)
          released = versions.where(status: "closed").or(versions.where(effective_date: (@today - 90)..@today)).count
          bugs = scope.joins(:type, :status).where(types: { name: "Bug" })
          [tile(t("releases"), released.to_s, t("last_90")),
           tile(t("next_release"), (v = versions.where(effective_date: @today..).order(:effective_date).first) ? v.name : "–", v ? I18n.l(v.effective_date, format: "%-d %b %Y") : t("none")),
           tile(t("open_bugs"), bugs.where(statuses: { is_closed: false }).count.to_s, t("across", count: @ids.length), nil),
           tile(t("bugs_closed"), bugs.where(statuses: { is_closed: true }).where(updated_at: (@today - 30).beginning_of_day..).count.to_s, t("last_30"))]
        end
      end
    end
  end
end
