# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Reports (change reports, ADR 0033; OpReports): dashboards of report widgets, shared or personal, found by name,
    # with their widgets in tabs per kind; and the figures of the widgets: cumulative flow from status journals,
    # velocity, burn-up, earned value, cost by type, created against resolved and cycle time. Plain Ruby, tested
    # without Rails; ReportsPage loads.
    module Reports
      TABS = %w[all projects work money hours agile risks delivery templates].freeze
      # Sections a tab always shows besides the dashboard's widgets (ReportsOverview).
      SECTIONS = { "all" => 2, "projects" => 1, "hours" => 2, "risks" => 2 }.freeze
      SIZES = %w[third half two_thirds full].freeze
      # key => [kind, default size]; kind decides the tab a widget shows on.
      WIDGETS = {
        "cumulative_flow" => %w[agile full], "velocity" => %w[agile half], "pi_predictability" => %w[agile half],
        "burn_up" => %w[agile half], "earned_value" => %w[projects full], "budget_burn" => %w[money half],
        "cost_by_type" => %w[money half], "dora" => %w[delivery full], "created_resolved" => %w[work half],
        "cycle_time" => %w[work half], "status" => %w[work half], "overdue" => %w[work full],
        "milestone_trend" => %w[projects full], "team_cost" => %w[money half]
      }.freeze
      # Dashboards to start from: name => widgets. A person makes their own from one.
      TEMPLATES = {
        "scrum_team" => %w[velocity burn_up cumulative_flow], "release_train" => %w[pi_predictability cumulative_flow velocity],
        "classic_project" => %w[earned_value milestone_trend overdue status], "money" => %w[budget_burn cost_by_type team_cost earned_value],
        "work" => %w[created_resolved cycle_time overdue status]
      }.freeze
      WEEKS = 8

      class << self
        # Dashboards whose name holds every word of the query, case-insensitive.
        def search(dashboards, query)
          words = query.to_s.downcase.split
          return dashboards if words.empty?

          dashboards.select { |d| words.all? { |w| d[:name].to_s.downcase.include?(w) } }
        end

        # { tab => how many of the dashboard's widgets show on it }.
        def counts(layout)
          normalise(layout).map { |w| WIDGETS[w["key"]][0] }.tally
        end

        # The tab to open: the asked one, else the first with a widget, else the first.
        def tab(asked, layout)
          TABS.include?(asked.to_s) ? asked.to_s : "all"
        end

        # A title the person gave the widget (12 November 2026): kept with its key and size, at most 80 characters.
        def own_title(item)
          title = (item["title"] || item[:title]).to_s.strip[0, 80]
          title.empty? ? {} : { "title" => title }
        end

        def normalise(layout)
          seen = {}
          Array(layout).filter_map do |w|
            key = (w["key"] || w[:key]).to_s
            next if !WIDGETS.key?(key) || seen[key]

            seen[key] = true
            size = (w["size"] || w[:size]).to_s
            { "key" => key, "size" => SIZES.include?(size) ? size : WIDGETS[key][1] }.merge(own_title(w))
          end
        end

        # Each milestone's date in the baseline against its date now, the furthest slip first. rows are { name:, project:,
        # baseline:, now:, moves: }; a milestone without a date is left out.
        def milestone_trend(rows)
          rows.select { |row| row[:now] }.map do |row|
            row.merge(slip: row[:baseline] ? (row[:now] - row[:baseline]).to_i : 0)
          end.sort_by { |row| -row[:slip] }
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

        # The bands of cumulative flow as polygons, the first status at the bottom: [{ status:, points: }]. weeks are
        # those of cumulative_flow. Statuses not in order go on top, New last.
        def flow_bands(weeks, order, width: 760, height: 190, left: 40, top: 8)
          peak = weeks.map { |w| w[:counts].values.sum }.max.to_i
          return [] if weeks.length < 2 || peak.zero?

          x = ->(i) { (left + (i * (width - left - 10).to_f / (weeks.length - 1))).round(1) }
          y = ->(v) { (top + height - (v * height.to_f / peak)).round(1) }
          line = ->(values) { values.each_with_index.map { |v, i| "#{x.call(i)},#{y.call(v)}" } }
          base = Array.new(weeks.length, 0)
          statuses = weeks.flat_map { |w| w[:counts].keys }.uniq
          (order.select { |s| statuses.include?(s) } + (statuses - order).sort_by { |s| s == "New" ? 1 : 0 }).map do |status|
            upper = base.each_with_index.map { |b, i| b + weeks[i][:counts][status].to_i }
            points = (line.call(upper) + line.call(base).reverse).join(" ")
            base = upper
            { status:, points: }
          end
        end

        # Per week how many work items were made and how many closed. items are { created: date, closed: date or nil }.
        def created_resolved(items, weeks)
          weeks.map do |week|
            days = week..(week + 6)
            { week:, created: items.count { |i| days.cover?(i[:created]) }, resolved: items.count { |i| i[:closed] && days.cover?(i[:closed]) } }
          end
        end

        def working_days(from, to) = (from...to).count { |d| d.cwday < 6 }

        # Average working days from the first change to start until the first end after it, per type, longest first.
        # changes are [{ id:, at: date, status:, type: }].
        def cycle_times(changes, start:, ends:)
          spans = changes.group_by { |c| c[:id] }.filter_map do |_, list|
            list = list.sort_by { |c| c[:at] }
            begun = list.find { |c| c[:status] == start }
            done = begun && list.find { |c| c[:at] >= begun[:at] && ends.include?(c[:status]) }
            [begun[:type], working_days(begun[:at], done[:at])] if done
          end
          spans.group_by(&:first).transform_values { |pairs| (pairs.sum(&:last).to_f / pairs.length).round(1) }
               .sort_by { |_, days| -days }.to_h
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
