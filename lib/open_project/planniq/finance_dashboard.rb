# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The Dashboards tab of Finances (OpFinances): the same budgets, hours and costs as its other tabs, seen in widgets.
    # There are no invoices on the instance, so the board's Invoicing widget has no place here yet. The sums are plain
    # Ruby; a line is { name:, budget:, spent:, forecast:, kind:, funding: }, an entry { on:, cost:, label: }.
    module FinanceDashboard
      # The widgets of the Dashboards tab, in the order of the board.
      WIDGETS = %w[burn types months what_if health alerts invoicing items split teams people].freeze

      TEAMS = %i[scrum_team kanban_team].freeze
      MONTHS = 6

      module_function

      # The last months up to this one, as the first of each month.
      def months(today, count = MONTHS)
        first = Date.new(today.year, today.month, 1)
        Array.new(count) { |i| first << (count - 1 - i) }
      end

      # What was spent per month: [[month, cost], ...] over the months given.
      def per_month(entries, months)
        months.map { |month| [month, entries.select { |e| e[:on] >= month && e[:on] < (month >> 1) }.sum { |e| e[:cost].to_f }] }
      end

      # The same added up: what had been spent by the end of each month, with what came before the first month.
      def burn_up(entries, months)
        running = entries.select { |e| e[:on] < months.first }.sum { |e| e[:cost].to_f }
        per_month(entries, months).map { |month, cost| [month, running += cost] }
      end

      # Lines with a budget, the fullest forecast first: :used and :forecast_share in percent.
      def health(lines)
        lines.select { |l| l[:budget].to_f.positive? }.map do |line|
          line.merge(used: (line[:spent].to_f / line[:budget] * 100).round, forecast_share: (line[:forecast].to_f / line[:budget] * 100).round)
        end.sort_by { |line| -line[:forecast_share] }
      end

      def alerts(lines, threshold) = health(lines).select { |line| line[:forecast_share] >= threshold }

      # Where the money sits: lean (trains and teams) apart from fixed budgets, because they do not mix.
      def split(lines)
        lean, fixed = lines.partition { |l| %i[share cost].include?(l[:funding]&.to_sym) }
        { lean: totals(lean), fixed: totals(fixed) }
      end

      def totals(lines)
        { budget: lines.sum { |l| l[:budget].to_f }, spent: lines.sum { |l| l[:spent].to_f }, forecast: lines.sum { |l| l[:forecast].to_f } }
      end

      def teams(lines)
        lines.select { |l| TEAMS.include?(l[:kind]&.to_sym) && l[:spent].to_f.positive? }.sort_by { |l| -l[:spent].to_f }
      end

      # The largest amounts by label: [[label, amount], ...].
      def top(entries, count)
        entries.group_by { |e| e[:label] }.map { |label, list| [label, list.sum { |e| e[:cost].to_f }] }.sort_by { |_, cost| -cost }.first(count)
      end
    end
  end
end
