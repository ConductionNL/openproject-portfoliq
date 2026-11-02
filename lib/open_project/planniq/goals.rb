# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Strategic goals (change goals, ADRs 0029, 0035, 0037; OpGoals, OpEcGoals, OpValueStreamGoal*): a Goal and its Key
    # results are work items; a key result's progress comes from its measure, a goal's from its key results, never by
    # hand; owners check in with a dated status. The rules are plain Ruby here; GoalsPage loads. Needs Rails below.
    module Goals
      GOAL = "Goal"
      KEY_RESULT = "Key result"
      STATUSES = %w[on_track at_risk off_track].freeze
      TABS = %w[goals key_results leads check_ins].freeze
      FIELDS = { "kr_start_field" => ["Start value", "float"], "kr_current_field" => ["Current value", "float"],
                 "kr_target_field" => ["Target value", "float"], "kr_unit_field" => ["Unit", "string"] }.freeze
      # The check-ins of the last weeks on the Check-ins tab.
      WEEKS = 6
      RING = 2 * Math::PI * 26

      class << self
        # (current - start) / (target - start) in percent, from 0 to 100; nil without a measure.
        def progress(start, current, target)
          start = start.to_f
          return nil if current.nil? || target.nil? || target.to_f == start

          (((current.to_f - start) / (target.to_f - start)) * 100).round.clamp(0, 100)
        end

        # The average of the key results that have a measure; nil without any.
        def goal_progress(percents)
          values = percents.compact
          values.empty? ? nil : (values.sum.to_f / values.length).round
        end

        # The stroke of a progress ring of radius 26: [filled, rest].
        def ring(percent)
          filled = (RING * percent.to_i / 100.0).round(1)
          [filled, (RING - filled).round(1)]
        end

        # "1,240 of 2,000", "63 of 80 %", "met".
        def measure_text(current, target, unit = nil)
          return nil if current.nil? || target.nil?

          number = ->(v) { v.to_f == v.to_i ? v.to_i.to_s.reverse.scan(/\d{1,3}/).join(",").reverse : v.to_f.to_s }
          [number.call(current), "of", number.call(target), (unit unless unit.to_s.strip.empty?)].compact.join(" ")
        end

        # The years a goal spans: "2026 to 2027", or one year.
        def horizon(start, due)
          return nil if start.nil? && due.nil?

          years = [start&.year, due&.year].compact.uniq
          years.length == 1 ? years.first.to_s : "#{years.min} to #{years.max}"
        end
      end
    end
  end
end
