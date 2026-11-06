# frozen_string_literal: true

module OpenProject
  module Planniq
    # The saved reports of Finances (OpFinances): each is a list of rows from the same budgets, hours, invoices and orders
    # as the rest of Finances, with figures above it and bars beside it. A report answers
    # { columns: [[key, format]], rows: [{ name:, sub:, values: [...] }], bar: column index, figures: [[key, value, format]] }.
    # A format is eur, pct, hours, ratio or text. Needs Rails.
    module FinanceReports
      GROUPS = { "budgets" => %w[months forecast funding changes tolerances], "costs" => %w[cost_type people missing_time suppliers],
                 "progress" => %w[earned_value progress_spend], "lean" => %w[lean_train team_cost feature_cost epic_spend capacity],
                 "income" => %w[hours_customer invoices margin cash_flow], "audit" => %w[late_bookings cost_rates accruals] }.freeze
      MONTHS = 3
      WEEKS = 4
      # Hours are booked by the fifth of the next month; what comes later counts as booked after the period closed.
      CLOSE_DAY = 5

      class << self
        def key?(key) = GROUPS.values.flatten.include?(key.to_s)

        def run(key, finances, user, today: Date.today)
          return unless key?(key)

          lines = finances[:lines]
          send(key, lines, FinanceDashboardPage.hours(lines.map { |l| l[:id] }), user, today)
        end

        private

        def rows_total(rows, column) = rows.sum { |r| r[:values][column].to_f }

        def months(lines, entries, _user, today)
          list = Array.new(MONTHS) { |i| Date.new(today.year, today.month, 1) << (MONTHS - 1 - i) }
          by_project = entries.group_by { |e| e[:project] }
          rows = lines.filter_map do |line|
            costs = list.map { |m| Array(by_project[line[:id]]).select { |e| e[:on] >= m && e[:on] < (m >> 1) }.sum { |e| e[:cost].to_f } }
            { name: line[:name], sub: line[:label], values: costs + [costs.sum] } if costs.sum.positive?
          end.sort_by { |r| -r[:values].last }
          { columns: list.map { |m| [I18n.l(m, format: "%B"), :eur] } + [["total", :eur]], rows:, bar: MONTHS,
            figures: [["total", rows_total(rows, MONTHS), :eur], ["budgets", rows.length, :text]] }
        end

        def forecast(lines, _entries, _user, _today)
          rows = lines.select { |l| l[:budget].to_f.positive? }.map do |l|
            { name: l[:name], sub: l[:label], values: [l[:budget], l[:spent], l[:forecast], l[:left], (l[:forecast].to_f / l[:budget] * 100).round] }
          end.sort_by { |r| -r[:values].last }
          { columns: [["budget", :eur], ["spent", :eur], ["forecast", :eur], ["left", :eur], ["forecast_share", :pct]], rows:, bar: 4,
            figures: [["budget", rows_total(rows, 0), :eur], ["forecast", rows_total(rows, 2), :eur], ["over_budget", rows.count { |r| r[:values][3].to_f.negative? }, :text]] }
        end

        def funding(lines, _entries, _user, _today)
          split = FinanceDashboard.split(lines)
          rows = { "lean" => split[:lean], "fixed" => split[:fixed] }.map { |key, t| { name: I18n.t("planniq.money.reports.funding_kinds.#{key}"), values: [t[:budget], t[:spent], t[:forecast]] } }
          { columns: [["budget", :eur], ["spent", :eur], ["forecast", :eur]], rows:, bar: 0, figures: [["budget", rows_total(rows, 0), :eur], ["spent", rows_total(rows, 1), :eur]] }
        end

        def cost_type(_lines, entries, _user, _today)
          rows = entries.group_by { |e| e[:type] }.map { |type, list| { name: type, values: [list.sum { |e| e[:hours].to_f }, list.sum { |e| e[:cost].to_f }] } }.sort_by { |r| -r[:values][1] }
          { columns: [["hours", :hours], ["cost", :eur]], rows:, bar: 1, figures: [["cost", rows_total(rows, 1), :eur], ["hours", rows_total(rows, 0), :hours]] }
        end

        def people(_lines, entries, _user, _today)
          rows = entries.group_by { |e| e[:person] }.map { |name, list| { name:, values: [list.sum { |e| e[:hours].to_f }, list.sum { |e| e[:cost].to_f }] } }.sort_by { |r| -r[:values][1] }
          { columns: [["hours", :hours], ["cost", :eur]], rows:, bar: 1, figures: [["people", rows.length, :text], ["hours", rows_total(rows, 0), :hours], ["cost", rows_total(rows, 1), :eur]] }
        end

        def suppliers(_lines, _entries, user, _today)
          list = FinanceDashboardPage.billing(user)[:commitments]
          rows = list.map { |c| { name: c.supplier, sub: "#{c.number} · #{c.project.name}", values: [c.amount.to_f, c.expected.to_s] } }
          { columns: [["committed", :eur], ["expected", :text]], rows:, bar: 0, figures: [["committed", rows_total(rows, 0), :eur], ["orders", rows.length, :text]] }
        end

        def earned_value(lines, _entries, _user, _today)
          rows = lines.select { |l| l.dig(:value, :spi) || l.dig(:value, :cpi) }.map do |l|
            v = l[:value]
            { name: l[:name], sub: l[:label], values: [v[:pv], v[:ev], v[:ac], v[:spi], v[:cpi]] }
          end
          { columns: [["planned_value", :eur], ["earned_value", :eur], ["actual_cost", :eur], ["spi", :ratio], ["cpi", :ratio]], rows:, bar: 2,
            figures: [["behind", rows.count { |r| r[:values][3] && r[:values][3] < 1 }, :text], ["over_cost", rows.count { |r| r[:values][4] && r[:values][4] < 1 }, :text]] }
        end

        def progress_spend(lines, _entries, _user, _today)
          rows = lines.select { |l| l[:budget].to_f.positive? && l[:progress] }.map do |l|
            done = l[:progress].to_f.round
            spent = (l[:spent].to_f / l[:budget] * 100).round
            { name: l[:name], sub: l[:label], values: [done, spent, done - spent] }
          end.sort_by { |r| r[:values][2] }
          { columns: [["done", :pct], ["spent_share", :pct], ["gap", :pct]], rows:, bar: 1, figures: [["behind_spend", rows.count { |r| r[:values][2].negative? }, :text], ["budgets", rows.length, :text]] }
        end

        def team_cost(lines, _entries, _user, _today)
          rows = FinanceDashboard.teams(lines).map { |l| { name: l[:name], values: [l[:hours], l[:spent]] } }
          { columns: [["hours", :hours], ["cost", :eur]], rows:, bar: 1, figures: [["teams", rows.length, :text], ["cost", rows_total(rows, 1), :eur]] }
        end

        def invoices(_lines, _entries, user, today)
          list = FinanceDashboardPage.billing(user, today:)[:contracts]
          rows = list.map { |c| { name: c[:contract].customer, sub: c[:contract].project.name, values: [c[:invoiced], c[:paid], c[:invoiced] - c[:paid], c[:overdue], c[:to_invoice]] } }
          { columns: [["invoiced", :eur], ["paid", :eur], ["open", :eur], ["overdue", :eur], ["to_invoice", :eur]], rows:, bar: 0,
            figures: [["invoiced", rows_total(rows, 0), :eur], ["open", rows_total(rows, 2), :eur], ["overdue", rows_total(rows, 3), :eur]] }
        end

        def margin(lines, _entries, user, today)
          list = FinanceDashboardPage.billing(user, today:)[:contracts]
          forecast = lines.to_h { |l| [l[:id], l[:forecast].to_f] }
          rows = list.map do |c|
            value = c[:contract].value.to_f
            cost = forecast[c[:contract].project_id].to_f
            { name: c[:contract].project.name, sub: c[:contract].customer, values: [value, cost, value - cost, value.positive? ? ((value - cost) / value * 100).round : 0] }
          end
          { columns: [["contract", :eur], ["forecast", :eur], ["margin", :eur], ["margin_share", :pct]], rows:, bar: 0, figures: [["contract", rows_total(rows, 0), :eur], ["margin", rows_total(rows, 2), :eur]] }
        end

        def changes(lines, _entries, user, _today)
          ids = lines.map { |l| l[:id] }
          items = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { name: "Change request" }).includes(:status, :project).to_a
          rows = items.map do |wp|
            cost = Decide.brief(wp.description)[:rows].find { |key, _| key == "Cost" }&.last
            { name: wp.subject, sub: wp.project&.name, values: [ItemKeys.of(wp), cost.to_s, wp.status&.name.to_s] }
          end
          { columns: [["id", :text], ["cost", :text], ["state", :text]], rows:, bar: nil, figures: [["changes", rows.length, :text], ["open", items.count { |wp| !wp.status&.is_closed }, :text]] }
        end

        def tolerances(lines, _entries, _user, _today)
          stages = ::Planniq::Stage.where(project_id: lines.map { |l| l[:id] }).where.not(budget: nil).where(closed_on: nil).includes(:project).order(:position).to_a
          rows = stages.select(&:forecast_cost).map do |stage|
            deviation = ((stage.forecast_cost.to_f - stage.budget.to_f) / stage.budget.to_f * 100).round(1)
            { name: "#{stage.project.name}, #{stage.name}", values: [stage.budget.to_f, stage.forecast_cost.to_f, deviation, stage.tolerance_percent] }
          end
          { columns: [["budget", :eur], ["forecast", :eur], ["deviation", :pct], ["tolerance", :pct]], rows:, bar: 1,
            figures: [["over_tolerance", rows.count { |r| r[:values][2].abs > r[:values][3] }, :text], ["stages", rows.length, :text]] }
        end

        def missing_time(_lines, entries, _user, today)
          last = today - today.cwday + 1
          weeks = Array.new(WEEKS) { |i| last - (7 * (i + 1)) }
          rows = entries.group_by { |e| e[:person] }.filter_map do |person, list|
            booked = list.map { |e| e[:on] - e[:on].cwday + 1 }.uniq
            missing = weeks.reject { |week| booked.include?(week) }
            { name: person, values: [missing.length, missing.map { |w| I18n.l(w, format: "%-d %b") }.reverse.join(", ")] } if missing.any?
          end.sort_by { |r| -r[:values][0] }
          { columns: [["weeks", :text], ["from", :text]], rows:, bar: 0, figures: [["people", rows.length, :text], ["weeks", rows.sum { |r| r[:values][0] }, :text]] }
        end

        def lean_train(_lines, _entries, user, today)
          budgets = ::Planniq::LeanBudget.where(year: today.year).includes(:project).select { |lb| MoneyPages.allowed?(user, lb.project) }
          rows = budgets.flat_map do |lb|
            MoneyPages.lean(lb.project, user, year: today.year)[:rows].flat_map do |row|
              row[:trains].map { |t| { name: t[:train].name, sub: row[:guardrail].label, values: [t[:percent], t[:amount], t[:spent], t[:amount].to_f - t[:spent].to_f] } }
            end
          end
          { columns: [["share", :pct], ["budget", :eur], ["spent", :eur], ["left", :eur]], rows:, bar: 2, figures: [["budget", rows_total(rows, 1), :eur], ["spent", rows_total(rows, 2), :eur]] }
        end

        def item_cost(type, lines, entries, user)
          ids = lines.map { |l| l[:id] }
          items = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { name: type }).includes(:project).to_a
          kids = ::WorkPackage.where(parent_id: items.map(&:id)).pluck(:parent_id, :id).group_by(&:first).transform_values { |list| list.map(&:last) }
          cost = entries.select { |e| e[:item] }.group_by { |e| e[:item] }.transform_values { |list| list.sum { |e| e[:cost].to_f } }
          items.map { |wp| [wp, cost[wp.id].to_f + kids[wp.id].to_a.sum { |id| cost[id].to_f }] }
        end

        def feature_cost(lines, entries, user, _today)
          rows = item_cost("Feature", lines, entries, user).map { |wp, cost| { name: wp.subject, sub: [ItemKeys.of(wp), wp.project&.name].compact.join(" · "), values: [wp.story_points.to_i, cost] } }.sort_by { |r| -r[:values][1] }
          { columns: [["points", :text], ["cost", :eur]], rows:, bar: 1, figures: [["features", rows.length, :text], ["cost", rows_total(rows, 1), :eur]] }
        end

        def epic_spend(lines, entries, user, _today)
          rows = item_cost("Epic", lines, entries, user).map do |wp, cost|
            planned = Decide.brief(wp.description)[:rows].find { |key, _| key == "Budget asked" }&.last
            { name: wp.subject, sub: [ItemKeys.of(wp), wp.project&.name].compact.join(" · "), values: [planned.to_s, cost] }
          end.sort_by { |r| -r[:values][1] }
          { columns: [["business_case", :text], ["spent", :eur]], rows:, bar: 1, figures: [["epics", rows.length, :text], ["spent", rows_total(rows, 1), :eur]] }
        end

        def capacity(_lines, _entries, user, _today)
          trains = ::Project.visible(user).active.select { |project| Attributes.kind_of(project).to_s == "release_train" }
          rows = trains.map do |train|
            teams = PiPages.teams(train).map(&:id)
            points = ::WorkPackage.visible(user).where(project_id: teams).where.not(sprint_id: nil).joins(:type).group("types.name").sum(:story_points)
            bugs = points["Bug"].to_i
            features = points.reject { |name, _| name == "Bug" }.values.sum(&:to_i)
            { name: train.name, values: [features, bugs, features + bugs] }
          end
          { columns: [["new_work", :text], ["bugs", :text], ["points", :text]], rows:, bar: 2, figures: [["trains", rows.length, :text], ["points", rows.sum { |r| r[:values][2] }, :text]] }
        end

        def cash_flow(lines, entries, user, today)
          recent = (1..MONTHS).map { |i| today.beginning_of_month << i }
          per_month = recent.sum { |m| entries.select { |e| e[:on] >= m && e[:on] < (m >> 1) }.sum { |e| e[:cost].to_f } } / MONTHS
          open = FinanceDashboardPage.billing(user, today:)[:contracts].flat_map { |c| c[:invoices] }.reject(&:paid_on)
          rows = (0...MONTHS).map do |i|
            month = today.beginning_of_month >> i
            coming = open.select { |invoice| invoice.due_on && (i.zero? ? invoice.due_on < (month >> 1) : invoice.due_on.between?(month, (month >> 1) - 1)) }.sum { |invoice| invoice.amount.to_f }
            { name: I18n.l(month, format: "%B %Y"), values: [per_month, coming, coming - per_month] }
          end
          _ = lines
          { columns: [["going_out", :eur], ["coming_in", :eur], ["net", :eur]], rows:, bar: 0, figures: [["going_out", rows_total(rows, 0), :eur], ["coming_in", rows_total(rows, 1), :eur]] }
        end

        def late_bookings(lines, _entries, _user, _today)
          entries = ::TimeEntry.where(project_id: lines.map { |l| l[:id] }).includes(:user, :project).select do |entry|
            entry.created_at.to_date > (entry.spent_on.end_of_month + CLOSE_DAY)
          end
          rows = entries.group_by { |e| [e.user&.name, e.spent_on.beginning_of_month] }.map do |(name, month), list|
            { name: name.to_s, sub: I18n.l(month, format: "%B %Y"), values: [list.sum { |e| e.hours.to_f }, list.length] }
          end.sort_by { |r| -r[:values][0] }
          { columns: [["hours", :hours], ["bookings", :text]], rows:, bar: 0, figures: [["bookings", rows.sum { |r| r[:values][1] }, :text], ["hours", rows_total(rows, 0), :hours]] }
        end

        def cost_rates(_lines, entries, _user, _today)
          rows = entries.group_by { |e| e[:person] }.map do |name, list|
            hours = list.sum { |e| e[:hours].to_f }
            { name:, values: [hours.positive? ? (list.sum { |e| e[:cost].to_f } / hours).round(2) : 0, hours] }
          end.sort_by { |r| -r[:values][0] }
          { columns: [["rate", :eur], ["hours", :hours]], rows:, bar: 0, figures: [["default_rate", MoneyPages.rate, :eur], ["people", rows.length, :text]] }
        end

        def accruals(_lines, _entries, user, today)
          billing = FinanceDashboardPage.billing(user, today:)
          income = billing[:contracts].map { |c| { name: c[:contract].customer, sub: c[:contract].project.name, values: [I18n.t("planniq.money.reports.columns.to_invoice"), c[:contract].unbilled.to_f] } }
          cost = billing[:commitments].map { |c| { name: c.supplier, sub: c.project.name, values: [I18n.t("planniq.money.reports.columns.committed"), c.amount.to_f] } }
          rows = (income + cost).select { |r| r[:values][1].positive? }
          { columns: [["kind", :text], ["amount", :eur]], rows:, bar: 1, figures: [["to_invoice", income.sum { |r| r[:values][1] }, :eur], ["committed", cost.sum { |r| r[:values][1] }, :eur]] }
        end

        def hours_customer(lines, entries, user, today)
          contracts = FinanceDashboardPage.billing(user, today:)[:contracts].map { |c| c[:contract] }
          rows = contracts.map do |c|
            list = entries.select { |e| e[:project] == c.project_id }
            { name: c.customer, sub: c.project.name, values: [list.sum { |e| e[:hours].to_f }, list.sum { |e| e[:cost].to_f }, c.unbilled.to_f] }
          end
          _ = lines
          { columns: [["hours", :hours], ["cost", :eur], ["unbilled", :eur]], rows:, bar: 0, figures: [["hours", rows_total(rows, 0), :hours], ["unbilled", rows_total(rows, 2), :eur]] }
        end
      end
    end
  end
end
