# frozen_string_literal: true

module OpenProject
  module Planniq
    # The charts of the Burndown and Velocity widgets as the twin draws them (16 November 2026, design-system ADR 0039):
    # made for a widget, a fixed height whatever the width of the card. This works out what they show, in a box of
    # 100 by 100 that the view stretches over the widget's width; thematiq gives the box its 150 px. Plain Ruby.
    module WidgetCharts
      module_function

      # b: { total:, left: [[day, points]], ideal: [[day, points]], days: [day, ...] } (AgilePages.burn).
      # Returns nil without working days, else the day of the sprint, the points left now and ideally, the state
      # (:on_track, :behind or :at_risk), the line of points left, the ideal line and where today is, each as x and y
      # in the box (y 0 at the top).
      def burndown(b)
        days = Array(b && b[:days])
        return nil if days.empty?

        total = b[:total].to_i
        left = Array(b[:left]).map(&:last)
        day = [left.length, 1].max
        now = left.last || total
        ideal_today = days.length > 1 ? (total - (total.to_f * (day - 1) / (days.length - 1))).round : 0
        behind = now - ideal_today
        state = if behind <= 0 then :on_track
                elsif behind <= total * 0.25 then :behind
                else :at_risk
                end
        max = [total, 1].max
        x = ->(i) { days.length > 1 ? (100.0 * i / (days.length - 1)).round(2) : 0.0 }
        y = ->(v) { (100.0 * (1 - (v.to_f / max))).round(2) }
        { day:, days: days.length, total:, now:, done: total - now, ideal_today:, state:,
          left: left.each_with_index.map { |v, i| [x.(i), y.(v)] },
          ideal: [[0.0, y.(total)], [100.0, y.(0)]],
          today: x.(day - 1), ticks: [max, (max / 2.0).round, 0].uniq }
      end

      # rows: the finished sprints, oldest first, as { sprint:, planned:, done: } (AgilePages.team[:velocity]);
      # running: the running sprint's { name:, planned:, done: } or nil; average: the average done.
      # Returns the bars, committed and done, each with its height in the box, and the average as a height.
      def velocity(rows, average: nil, running: nil)
        bars = Array(rows).map { |r| { name: name_of(r), planned: r[:planned].to_i, done: r[:done].to_i, now: false } }
        bars << { name: running[:name].to_s, planned: running[:planned].to_i, done: running[:done].to_i, now: true } if running
        return nil if bars.empty?

        # room above the highest bar for its number
        max = [bars.map { |r| [r[:planned], r[:done]].max }.max.to_f * 1.25, 1].max
        h = ->(v) { (100.0 * v / max).round(2) }
        { bars: bars.map { |r| r.merge(planned_h: h.(r[:planned]), done_h: h.(r[:done])) },
          average:, average_h: average && h.(average) }
      end

      def name_of(row)
        sprint = row[:sprint]
        sprint.respond_to?(:name) ? sprint.name.to_s : (row[:name] || sprint).to_s
      end
    end
  end
end
