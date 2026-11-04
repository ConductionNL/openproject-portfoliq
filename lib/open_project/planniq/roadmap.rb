# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # A project's Roadmaps (OpGantt): releases as lanes on a scale of weeks, their epics and features as bars, a
    # diamond on the target date and a line on today. Plain Ruby, tested without Rails; RoadmapPage loads.
    module Roadmap
      MIN_WEEKS = 5

      class << self
        # The Mondays that hold every date, at least MIN_WEEKS of them.
        def weeks(dates, today: Date.today)
          known = (dates.compact + [today]).sort
          first = known.first - (known.first.cwday - 1)
          count = [((known.last - first).to_i / 7) + 1, MIN_WEEKS].max
          Array.new(count) { |i| first + (i * 7) }
        end

        # Where a date falls on the scale, in percent.
        def left(date, weeks)
          days = weeks.length * 7
          ((date - weeks.first).to_f / days * 100).round(2)
        end

        def width(from, to, weeks)
          days = weeks.length * 7
          (((to - from).to_i + 1).to_f / days * 100).round(2)
        end

        # The state of a release: not planned without a date, in progress once work started, else planned.
        def state(target, started)
          return :none unless target

          started ? :progress : :planned
        end

        # A work item's bar: it starts on its own date or the day it was made, and ends on its due date, the target
        # of its release or a fortnight on.
        def span(start, due, created, target)
          from = start || created
          to = due || target || (from + 14)
          [from, [to, from].max]
        end

        # The month around a date, Monday first, as lists of seven days.
        def month(day)
          first = Date.new(day.year, day.month, 1)
          last = first.next_month - 1
          from = first - (first.cwday - 1)
          to = last + (7 - last.cwday)
          (from..to).each_slice(7).to_a
        end
      end
    end
  end
end
