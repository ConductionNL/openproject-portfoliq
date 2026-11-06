# frozen_string_literal: true

module OpenProject
  module Planniq
    # The saved reports of Finances (OpFinances): each is a list of rows from the same budgets, hours, invoices and orders
    # as the rest of Finances, with figures above it and bars beside it. A report answers
    # { columns: [[key, format]], rows: [{ name:, sub:, values: [...] }], bar: column index, figures: [[key, value, format]] }.
    # A format is eur, pct, hours, ratio or text. Needs Rails.
    module FinanceReports
      GROUPS = { "budgets" => %w[months forecast funding], "costs" => %w[cost_type people suppliers],
                 "progress" => %w[earned_value progress_spend], "lean" => %w[team_cost],
                 "income" => %w[invoices margin hours_customer] }.freeze
      MONTHS = 3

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
