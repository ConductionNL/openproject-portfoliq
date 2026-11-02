# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Reports (change reports, ADR 0033; OpReports): dashboards as grids of report widgets, shared or personal, found
    # by name; and the figures of the widgets: cumulative flow from status journals, velocity, burn-up, earned value,
    # cost by type and work items by status. Plain Ruby, tested without Rails; ReportsPage loads.
    module Reports
      TABS = %w[all agile classic money mine].freeze
      SIZES = %w[third half two_thirds full].freeze
      # key => [kind, default size]; kind decides the tab a dashboard of it shows on.
      WIDGETS = {
        "cumulative_flow" => %w[agile two_thirds], "velocity" => %w[agile third], "burn_up" => %w[agile half],
        "status" => %w[classic half], "earned_value" => %w[money half], "cost_by_type" => %w[money half],
        "dora" => %w[agile third]
      }.freeze
      WEEKS = 8

      class << self
        # Dashboards whose name holds every word of the query, case-insensitive.
        def search(dashboards, query)
          words = query.to_s.downcase.split
          return dashboards if words.empty?

          dashboards.select { |d| words.all? { |w| d[:name].to_s.downcase.include?(w) } }
        end

        # The tab a dashboard shows on: the kind most of its widgets have.
        def kind(layout)
          kinds = layout.map { |w| WIDGETS.dig(w["key"] || w[:key], 0) }.compact
          kinds.empty? ? "classic" : kinds.tally.max_by { |k, n| [n, k == "agile" ? 1 : 0] }.first
        end

        def normalise(layout)
          seen = {}
          Array(layout).filter_map do |w|
            key = (w["key"] || w[:key]).to_s
            next if !WIDGETS.key?(key) || seen[key]

            seen[key] = true
            size = (w["size"] || w[:size]).to_s
            { "key" => key, "size" => SIZES.include?(size) ? size : WIDGETS[key][1] }
          end
        end

        # The Mondays of the last count weeks up to today.
        def weeks(today = Date.today, count = WEEKS)
          monday = today - (today.cwday - 1)
          Array.new(count) { |i| monday - ((count - 1 - i) * 7) }
        end

        # Cumulative flow: how many work items were in each status at the end of each week. changes are
        # [{ id:, at: date, status: }], every status change of every work item, in any order.
        def cumulative_flow(changes, weeks)
          by_item = changes.group_by { |c| c[:id] }.transform_values { |list| list.sort_by { |c| c[:at] } }
          weeks.map do |week|
            ends = week + 6
            counts = Hash.new(0)
            by_item.each_value do |list|
              last = list.reverse.find { |c| c[:at] <= ends }
              counts[last[:status]] += 1 if last
            end
            { week:, counts: }
          end
        end

        # Burn-up: per week the points in scope and the points done. items are { points:, created: date, closed: date
        # or nil }.
        def burn_up(items, weeks)
          weeks.map do |week|
            ends = week + 6
            scope = items.select { |i| i[:created] && i[:created] <= ends }.sum { |i| i[:points].to_i }
            done = items.select { |i| i[:closed] && i[:closed] <= ends }.sum { |i| i[:points].to_i }
            { week:, scope:, done: }
          end
        end

        # Cost by type: { label => cost }, biggest first.
        def cost_by_type(entries, rate)
          entries.group_by { |e| e[:type] || "Other" }.transform_values { |list| list.sum { |e| e[:cost] || (e[:hours].to_f * rate) } }
                 .sort_by { |_, v| -v }.to_h
        end
      end
    end
  end
end
