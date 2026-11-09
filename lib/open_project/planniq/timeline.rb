# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The scale of the global Timelines page (change timelines, ADRs 0030, 0037; OpTimelines, OpEcTimelines): the
    # months on top, where a bar or a milestone sits on it, what a what-if scenario does to dates, and which
    # dependencies are late. Plain Ruby, tested without Rails; TimelinesPage loads from OpenProject.
    module Timeline
      TABS = %w[roadmap gantt milestones capacity].freeze
      # The scale starts this many months before today and runs this many months; a person moves it by a quarter.
      BEFORE = 3
      MONTHS = 15
      # The roadmap runs in weeks (OpTimelines): from the Monday of last week, thirteen weeks; a person moves it by four.
      WEEKS = 13
      WEEK_STEP = 4
      # The global Timelines page runs to the end of next year and scrolls sideways; the two years after it are
      # collapsed columns that open in the browser (9 November 2026).
      YEARS_AHEAD = 1
      LATER_YEARS = 2

      class << self
        def first_of_month(date) = Date.new(date.year, date.month, 1)

        # The last day the global page shows: 31 December, YEARS_AHEAD years after today's.
        def horizon(today = Date.today) = Date.new(today.year + YEARS_AHEAD, 12, 31)

        # The collapsed years after the horizon: [{ year:, units: [dates] }], the units in weeks (Mondays, going on
        # from the scale's last week) or months.
        def later_years(scale, today = Date.today)
          last = scale[:months].last[:date]
          (1..LATER_YEARS).map do |i|
            year = today.year + YEARS_AHEAD + i
            units = if scale[:unit] == :week
                      first = last + 7
                      first += 7 while first.year < year
                      (0..).lazy.map { |k| first + (k * 7) }.take_while { |d| d.year == year }.to_a
                    else
                      (0..11).map { |k| Date.new(year, 1, 1) >> k }
                    end
            { year:, units: }
          end
        end

        # The scale: { from:, to:, months: [{ date:, left:, width: }] } with left and width in percent. through: a
        # date the scale runs to instead of a number of months.
        def scale(today: Date.today, offset: 0, months: MONTHS, through: nil)
          from = first_of_month(today) << (BEFORE - offset.to_i)
          months = [((through.year * 12) + through.month) - ((from.year * 12) + from.month) + 1, 1].max if through
          to = (from >> months) - 1
          days = (to - from + 1).to_f
          list = Array.new(months) do |i|
            start = from >> i
            finish = (start >> 1) - 1
            { date: start, left: ((start - from) / days * 100).round(3), width: ((finish - start + 1) / days * 100).round(3) }
          end
          { from:, to:, unit: :month, months: list }
        end

        # The roadmap's scale in weeks, the same shape as scale: { from:, to:, unit: :week, months: [{ date:, left:, width: }] }.
        def weeks(today: Date.today, offset: 0, weeks: WEEKS, through: nil)
          from = today - ((today.cwday - 1) + 7) + (offset.to_i * WEEK_STEP * 7)
          weeks = [((through - from).to_i / 7) + 1, 1].max if through
          to = from + (weeks * 7) - 1
          width = (100.0 / weeks).round(3)
          { from:, to:, unit: :week, months: Array.new(weeks) { |i| { date: from + (i * 7), left: (i * 100.0 / weeks).round(3), width: } } }
        end

        # Where a bar from start to finish sits on the scale, cut at its edges: { left:, width:, cut_start:, cut_end: }
        # in percent, or nil when it falls outside or has no dates.
        def place(start, finish, scale)
          return nil if start.nil? && finish.nil?

          start ||= finish
          finish ||= start
          start, finish = finish, start if finish < start
          return nil if finish < scale[:from] || start > scale[:to]

          days = (scale[:to] - scale[:from] + 1).to_f
          from = [start, scale[:from]].max
          to = [finish, scale[:to]].min
          { left: ((from - scale[:from]) / days * 100).round(3), width: [((to - from + 1) / days * 100).round(3), 0.4].max,
            cut_start: start < scale[:from], cut_end: finish > scale[:to] }
        end

        # The spot of a single day (a milestone, today) in percent, or nil outside the scale.
        def spot(date, scale)
          return nil if date.nil? || date < scale[:from] || date > scale[:to]

          ((date - scale[:from] + 0.5) / (scale[:to] - scale[:from] + 1) * 100).round(3)
        end

        # A what-if scenario moves projects by days: { project_id => days }. Returns the date moved, or the date.
        def shift(date, project_id, scenario)
          days = scenario.to_h.transform_keys(&:to_s)[project_id.to_s].to_i
          date && days != 0 ? date + days : date
        end

        # Milestones a scenario moves past their own due date: [{ id:, subject:, from:, to: }].
        def impact(milestones, scenario)
          milestones.filter_map do |m|
            moved = shift(m[:due], m[:project_id], scenario)
            { id: m[:id], subject: m[:subject], project: m[:project], from: m[:due], to: moved } if moved != m[:due]
          end
        end

        # A dependency is late when what follows starts before what it follows has finished.
        def late?(predecessor_finish, successor_start)
          return false if predecessor_finish.nil? || successor_start.nil?

          successor_start <= predecessor_finish
        end

        # Planned points against capacity per sprint: { planned:, capacity:, state: :ok | :over | :none }.
        def load(planned, capacity)
          state = if capacity.to_i <= 0 then :none
                  elsif planned.to_i > capacity.to_i then :over
                  else :ok
                  end
          { planned: planned.to_i, capacity: capacity&.to_i, state: }
        end
      end
    end
  end
end
