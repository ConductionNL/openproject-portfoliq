# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The pages of money and time (change money-and-time): Finances across projects, a project's hours and budget, and
    # a portfolio's lean budget. Fixed budgets are OpenProject's (Budgets module); spent is what OpenProject's time
    # and cost entries cost, or their hours at planniq's rate when OpenProject has no rate. Only for who may see
    # budgets. The rules are in Money. Needs Rails.
    module MoneyPages
      class << self
        def rate = (Attributes.read["hourly_rate"].presence || Money::DEFAULT_RATE).to_f

        def allowed?(user, project) = user.admin? || user.allowed_in_project?(:view_budgets, project)

        # { project_id => { budget:, spent:, hours:, remaining: } } of each project on its own.
        def figures(ids)
          return {} if ids.empty?

          budgets = defined?(::Budget) ? ::Budget.where(project_id: ids).to_a.group_by(&:project_id).transform_values { |l| l.sum { |b| b.budget.to_f } } : {}
          hours = ::TimeEntry.where(project_id: ids).group(:project_id).sum(:hours)
          costs = ::TimeEntry.where(project_id: ids).where.not(costs: nil).group(:project_id).sum(:costs)
          entries = defined?(::CostEntry) ? ::CostEntry.where(project_id: ids).group(:project_id).sum(:costs) : {}
          remaining = ::WorkPackage.where(project_id: ids).joins(:status).where(statuses: { is_closed: false }).group(:project_id).sum(:remaining_hours)
          ids.to_h do |id|
            labour = costs[id].to_f.positive? ? costs[id].to_f : hours[id].to_f * rate
            [id, { budget: budgets[id].to_f, spent: labour + entries[id].to_f, hours: hours[id].to_f, remaining: remaining[id].to_f }]
          end
        end

        # Finances: every project with a budget or costs, by portfolio, with forecast, left and state; and the lean
        # budgets of the year.
        def finances(user, year: Date.today.year, all: false)
          rows = ProjectRows.build(ProjectRows.load(user:, archived: false, all:))[:rows]
          visible = ::Project.where(id: rows.map { |r| r[:id] }).to_a.select { |p| allowed?(user, p) }.to_h { |p| [p.id, p] }
          rows = rows.select { |r| visible.key?(r[:id]) }
          f = figures(rows.map { |r| r[:id] })
          starts = ::WorkPackage.where(project_id: rows.map { |r| r[:id] }).group(:project_id).minimum(:start_date)
          dgs = dg_values(rows.map { |r| r[:id] })
          committed = Billing.committed(::Planniq::Commitment.open.where(project_id: rows.map { |r| r[:id] }))
          lines = rows.filter_map do |row|
            n = f[row[:id]]
            next unless n[:budget].positive? || n[:spent].positive?

            forecast = Money.forecast(n[:spent], n[:remaining], rate) + committed[row[:id]].to_f
            finish = row[:finish_sort].present? ? Date.parse(row[:finish_sort].to_s) : nil
            row.merge(n).merge(forecast:, left: n[:budget] - forecast, state: Money.state(forecast, n[:budget]), dg: dgs[row[:id]],
                               funding: funding(row[:kind], n[:budget]), parent_name: visible[row[:id]].parent&.name,
                               value: Money.earned_value(budget: n[:budget], start: starts[row[:id]], finish:, progress: row[:progress], spent: n[:spent]))
          end
          lean = ::Planniq::LeanBudget.where(year:).includes(:project, :guardrails).to_a.select { |lb| lb.project.visible?(user) && allowed?(user, lb.project) }
          { lines:, lean:, year:, totals: { budget: lines.sum { |l| l[:budget] }, spent: lines.sum { |l| l[:spent] }, forecast: lines.sum { |l| l[:forecast] } } }
        end

        # Where a line's money comes from (OpFinances): trains share the lean budget, Scrum teams only show what they cost.
        def funding(kind, budget)
          return :cost if %i[scrum_team kanban_team].include?(kind&.to_sym) && !budget.positive?
          return :share if %i[release_train solution_train].include?(kind&.to_sym)

          :fixed
        end

        # A project's hours and budget.
        def project(project, user, today: Date.today)
          ids = [project.id]
          week = Home.week(today)
          mine = ::TimeEntry.where(project:, user:, spent_on: week.first..week.last).includes(:entity).order(spent_on: :desc).to_a
          month = today.beginning_of_month..today.end_of_month
          logged = ::TimeEntry.where(project:, spent_on: month).group(:user_id).sum(:hours)
          planned = ::WorkPackage.where(project:).where.not(assigned_to_id: nil).joins(:status).where(statuses: { is_closed: false })
                                 .group(:assigned_to_id).sum(:estimated_hours)
          people = ::User.where(id: (logged.keys + planned.keys).uniq).index_by(&:id)
          team = people.map { |id, u| { user: u, logged: logged[id].to_f, planned: planned[id].to_f } }.sort_by { |t| -t[:logged] }
          n = figures(ids)[project.id]
          by_item = ::TimeEntry.where(project:).where(entity_type: "WorkPackage").group(:entity_id).sum(:hours)
          items = ::WorkPackage.where(id: by_item.keys).index_by(&:id)
          budgets = defined?(::Budget) ? ::Budget.where(project:).to_a : []
          row = ProjectRows.build(ProjectRows.load(user:, archived: false, all: true))[:rows].find { |r| r[:id] == project.id }
          start = ::WorkPackage.where(project:).minimum(:start_date)
          finish = row && row[:finish_sort].present? ? Date.parse(row[:finish_sort].to_s) : ::WorkPackage.where(project:).maximum(:due_date)
          forecast = Money.forecast(n[:spent], n[:remaining], rate)
          {
            week: week.map { |d| [d, mine.select { |e| e.spent_on == d }.sum { |e| e.hours.to_f }] }, mine:, team:,
            budgets:, budget: n[:budget], spent: n[:spent], hours: n[:hours], forecast:, state: Money.state(forecast, n[:budget]),
            value: Money.earned_value(budget: n[:budget], start:, finish:, progress: row && row[:progress], spent: n[:spent]),
            entries: by_item.map { |id, hours| { wp: items[id], hours: hours.to_f, cost: hours.to_f * rate } }.select { |e| e[:wp] }.sort_by { |e| -e[:hours] }.first(15),
            # OpBudgets' tiles: this month's hours with how many people and work items, the estimate and the finish.
            month_log: month_log(project, month), estimated: estimated(project), finish:,
            # OpBudgets' log: per work item its entries, the demo's total for the project's remaining work left out.
            log: ::TimeEntry.where(project:, entity_type: "WorkPackage").where("hours < ?", 100).includes(:user, :activity).order(spent_on: :desc).limit(60)
                            .group_by(&:entity_id).filter_map { |id, rows| items[id] && [items[id], rows] }
          }
        end

        def month_log(project, month)
          entries = ::TimeEntry.where(project:, spent_on: month)
          { hours: entries.sum(:hours).to_f, people: entries.distinct.count(:user_id),
            items: entries.where(entity_type: "WorkPackage").distinct.count(:entity_id) }
        end

        # The estimate of the work: items without children, so a parent and its parts do not count twice.
        def estimated(project)
          scope = ::WorkPackage.where(project:)
          scope.where.not(id: scope.where.not(parent_id: nil).select(:parent_id)).sum(:estimated_hours).to_f
        end

        # A person's working week on a project (OpTimeCosts): per day their entries, and what they may log on.
        def week(project, user, day: Date.today)
          days = Home.week(day)
          entries = ::TimeEntry.where(project:, user:, spent_on: days.first..days.last).includes(:entity).order(:id).to_a
          lead = (id = Attributes.lead_id(project)) && ::User.find_by(id:)
          { days: days.map { |d| { day: d, entries: entries.select { |e| e.spent_on == d } } }, total: entries.sum { |e| e.hours.to_f }, lead:,
            submission: ::Planniq::WeekSubmission.find_by(project:, user:, monday: days.first),
            waiting: approver?(project, user) ? waiting(project) : [],
            contract: (::Planniq::Availability.find_by(user_id: user.id)&.contract_hours || 40).to_f,
            items: ::WorkPackage.visible(user).where(project:).joins(:status).where(statuses: { is_closed: false }).order(:subject).limit(60).to_a }
        end

        def approver?(project, user) = user.admin? || Attributes.lead_id(project).to_i == user.id

        # Weeks handed in that wait for the lead: [{ submission:, hours: }].
        def waiting(project)
          ::Planniq::WeekSubmission.where(project:, state: "submitted").includes(:user).order(:monday).map do |s|
            { submission: s, hours: ::TimeEntry.where(project:, user: s.user, spent_on: s.monday..(s.monday + 6)).sum(:hours).to_f }
          end
        end

        def submit_week!(project, user, day)
          record = ::Planniq::WeekSubmission.find_or_initialize_by(project:, user:, monday: Home.week(day).first)
          record.update!(state: "submitted", decided_by_id: nil)
        end

        def decide_week!(project, user, id, outcome)
          return unless %w[approved returned].include?(outcome)

          ::Planniq::WeekSubmission.find_by(project:, id:)&.update!(state: outcome, decided_by_id: user.id)
        end

        # true when logged, else the reason it was not.
        def log!(project, user, id:, day:, hours:, comment:)
          wp = ::WorkPackage.visible(user).find_by(project:, id:)
          return I18n.t("planniq.money.pick_item") unless wp

          result = ::TimeEntries::CreateService.new(user:).call(entity: wp, project:, spent_on: day, hours: hours.to_f, comments: comment.to_s,
                                                                activity: ::TimeEntryActivity.default || ::TimeEntryActivity.active.first)
          result.success? ? true : result.errors.full_messages.to_sentence
        end

        # A portfolio's lean budget for a year: guardrails per value stream with their trains (share, money, spent)
        # and their teams' cost; what is left for the portfolio's own projects.
        def lean(portfolio, user, year:)
          lb = ::Planniq::LeanBudget.find_by(project: portfolio, year:)
          # A guardrail per train directly under the portfolio, named after it (ADR 0014, 8 November 2026): a value
          # stream is only a label and holds no money. A solution train's guardrail covers its release trains.
          descendants = portfolio.descendants.where(active: true).to_a
          trains = descendants.select { |p| PiPages.train?(p) }
          ids = trains.map(&:id)
          tops = trains.reject { |t| ids.include?(t.parent_id) }
          shares = lb ? lb.train_shares.to_a.index_by(&:project_id) : {}
          year_range = Date.new(year, 1, 1)..Date.new(year, 12, 31)
          guardrails = lb ? lb.guardrails.order(:id).to_a : []
          rows = guardrails.map do |g|
            top = tops.find { |t| t.name == g.label }
            group = top ? [top] + trains.select { |t| t != top && t.lft > top.lft && t.rgt < top.rgt } : []
            line_trains = group.map do |t|
              teams = PiPages.teams(t)
              team_rows = teams.map { |team| { team:, hours: hours_in(team, year_range), cost: Money.cost(hours_in(team, year_range), rate) } }
              percent = shares[t.id]&.percent || (group.one? ? 100.0 : 0.0)
              percent = percent.to_f
              spent = Money.cost(hours_in(t, year_range), rate) + team_rows.sum { |r| r[:cost] }
              { train: t, percent:, amount: Money.share(g.amount, percent), spent:, teams: team_rows }
            end
            { guardrail: g, trains: line_trains, spent: line_trains.sum { |t| t[:spent] } }
          end
          summary = Money.guardrails(lb&.amount, guardrails.map { |g| [g.label, g.amount] })
          { lean: lb, year:, rows:, summary:, editable: user.admin? || Attributes.lead_id(portfolio) == user.id,
            labels: (tops.map(&:name) + guardrails.map(&:label)).uniq, trains: }
        end

        private

        def hours_in(project, range) = ::TimeEntry.where(project:, spent_on: range).sum(:hours).to_f

        def dg_values(ids)
          field = ::ProjectCustomField.find_by(name: Demo::DG_FIELD)
          return {} unless field

          options = field.custom_options.pluck(:id, :value).to_h
          ::CustomValue.where(customized_type: "Project", customized_id: ids, custom_field_id: field.id).where.not(value: [nil, ""])
                       .pluck(:customized_id, :value).to_h { |id, v| [id, options[v.to_i] || v] }
        end
      end
    end
  end
end
