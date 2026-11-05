# frozen_string_literal: true

require "date"
require_relative "agile"

module OpenProject
  module Planniq
    # The sums of an Agifall project (ADR 0012, 0025): where the stage stands against the tolerances of the project
    # board. Plain Ruby.
    module Agifall
      SPRINT_DAYS = 10

      class << self
        # The stage that is running: the first that is not closed.
        def current(stages) = stages.find { |stage| stage.closed_on.nil? }

        def state(stage, current)
          return :done if stage.closed_on

          stage.equal?(current) ? :now : :next
        end

        # Only the running stage closes, at its end stage review; only the last closed one opens again.
        def closable?(stage, current) = !stage.closed_on && stage.equal?(current)

        def reopenable?(stage, stages) = !!stage.closed_on && stage.equal?(stages.select(&:closed_on).last)

        # What is wrong with the values of a stage, as keys: a stage has both dates or neither, an end after its start,
        # and no negative figure.
        def problems(starts_on:, ends_on:, tolerance_days:, tolerance_percent:, money: [])
          list = []
          list << :both_dates if starts_on.nil? != ends_on.nil?
          list << :end_before_start if starts_on && ends_on && ends_on < starts_on
          list << :negative if [tolerance_days, tolerance_percent, *money].compact.any? { |value| value.to_f.negative? }
          list
        end

        # The working day the points left are done at this velocity, a sprint being ten working days. Nil without one.
        def forecast(left:, velocity:, today:)
          return nil unless velocity.to_f.positive?

          to_go = (left.to_f * SPRINT_DAYS / velocity).ceil
          day = today
          while to_go.positive?
            day += 1
            to_go -= 1 unless day.saturday? || day.sunday?
          end
          day
        end

        # A forecast against the stage end and its tolerance: { late:, state: } with state on_time, within or over.
        def time(forecast:, finish:, tolerance:)
          late = (forecast - finish).to_i
          { late:, state: late <= 0 ? :on_time : (late <= tolerance ? :within : :over) }
        end

        # A cost forecast against the budget and its tolerance: within or over.
        def cost(forecast:, budget:, percent:)
          forecast.to_f <= budget.to_f * (100 + percent.to_f) / 100 ? :within : :over
        end

        # The points per sprint it takes to finish by the stage end; nil when that day has passed.
        def needed(left:, today:, finish:)
          days = Agile.working_days(today + 1, finish).length
          days.positive? ? (left.to_f * SPRINT_DAYS / days).ceil : nil
        end

        # The chart of a stage, on the width and height of Agile.polyline: actual, ideal and forecast lines and where
        # the stage end and the tolerance fall. Days run to the later of the tolerance and the forecast.
        def chart(start:, finish:, limit:, forecast:, items:, today:, width: 700, height: 180, margin: 20)
          last = [limit, forecast].compact.max
          days = Agile.working_days(start, last)
          total = items.sum { |item| item[:points].to_i }
          max = [total, 1].max
          x = ->(day) { (margin + ((days.index(day) || days.count { |d| d <= day }) * step(days, width, margin))).round }
          y = ->(points) { (height - margin - (points.to_f * (height - (2.0 * margin)) / max)).round(1) }
          actual = Agile.burndown(items, start:, finish: [today, last].min, today:)
          ideal = Agile.ideal(total, start:, finish:)
          {
            actual: actual.map { |day, left| "#{x.call(day)},#{y.call(left)}" }.join(" "),
            ideal: ideal.map { |day, left| "#{x.call(day)},#{y.call(left)}" }.join(" "),
            forecast: forecast && actual.any? ? "#{x.call(actual.last.first)},#{y.call(actual.last.last)} #{x.call(forecast)},#{y.call(0)}" : nil,
            end_x: x.call(finish), limit_x: x.call(limit), right: width - margin, base: y.call(0)
          }
        end

        private

        def step(days, width, margin) = days.length > 1 ? (width - (2.0 * margin)) / (days.length - 1) : 0
      end
    end
  end
end
