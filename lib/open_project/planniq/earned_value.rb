# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Earned value of a project from its stages. Budget at completion is what the stages add up to; a stage has earned
    # its budget times its progress, was planned to have earned its budget times the time gone, and cost what is
    # entered. Plain Ruby; a stage answers budget, actual_cost, progress, starts_on and ends_on.
    module EarnedValue
      module_function

      def compute(stages, today: Date.today)
        planned = stages.select(&:budget)
        bac = planned.sum { |stage| stage.budget.to_f }
        pv = planned.sum { |stage| stage.budget.to_f * share(stage, today) }
        ev = planned.sum { |stage| stage.budget.to_f * stage.progress.to_f / 100 }
        ac = planned.sum { |stage| stage.actual_cost.to_f }
        spi = pv.positive? ? (ev / pv) : nil
        cpi = ac.positive? ? (ev / ac) : nil
        { bac:, pv:, ev:, ac:, spi:, cpi:, sv: ev - pv, cv: ev - ac, eac: cpi&.positive? ? bac / cpi : nil }
      end

      # How much of a stage's time has gone: 0 before it, 1 after it.
      def share(stage, today)
        return 0.0 unless stage.starts_on && stage.ends_on
        return 0.0 if today < stage.starts_on
        return 1.0 if today >= stage.ends_on

        (today - stage.starts_on).to_f / (stage.ends_on - stage.starts_on)
      end
    end
  end
end
