# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Money and time (change money-and-time, ADRs 0014, 0031, 0037; OpTimeCosts, OpBudgets, OpFinances, OpEcFinances,
    # OpValueStreamBudgets): forecast and state against a fixed budget, earned value (SPI, CPI), and a portfolio's lean
    # budget with a guardrail per value stream and a share per train. A fixed budget is OpenProject's; a lean budget
    # is planniq's. Plain Ruby, tested without Rails; MoneyPages loads.
    module Money
      # The rate an hour costs when OpenProject has no cost for it (no hourly rate set): a planniq setting.
      DEFAULT_RATE = 85
      AMBER = 90
      RED = 100

      class << self
        # Spent so far plus the remaining work at the project's rate.
        def forecast(spent, remaining_hours, rate)
          spent.to_f + (remaining_hours.to_f * rate.to_f)
        end

        # :none without a budget, :ok, :amber above 90 % of it, :red above 100 %.
        def state(forecast, budget)
          return :none if budget.to_f <= 0

          share = forecast.to_f / budget.to_f * 100
          return :red if share > RED
          return :amber if share > AMBER

          :ok
        end

        # Earned value: { pv:, ev:, ac:, spi:, cpi: } from the budget, the share of time gone, the share done and what
        # was spent. nil ratios when their divisor is 0.
        def earned_value(budget:, start:, finish:, progress:, spent:, today: Date.today)
          budget = budget.to_f
          elapsed = if start.nil? || finish.nil? || finish <= start then nil
                    else ((today - start).to_f / (finish - start)).clamp(0.0, 1.0)
                    end
          pv = elapsed && budget * elapsed
          ev = progress && budget * progress.to_f / 100
          { pv:, ev:, ac: spent.to_f, spi: ratio(ev, pv), cpi: ratio(ev, spent.to_f) }
        end

        # The guardrails of a lean budget: [{ label:, amount:, share: }], and what is left for the portfolio's own
        # projects. { rows:, total:, rest: }.
        def guardrails(total, amounts)
          total = total.to_f
          rows = amounts.map { |label, amount| { label:, amount: amount.to_f, share: total.positive? ? (amount.to_f / total * 100).round : 0 } }
          { rows:, total:, rest: total - rows.sum { |r| r[:amount] } }
        end

        # A train's share of its value stream's guardrail, in money.
        def share(guardrail, percent) = guardrail.to_f * percent.to_f / 100

        # Hours times rate, for a team that has no budget of its own.
        def cost(hours, rate) = hours.to_f * rate.to_f

        def ratio(numerator, divisor)
          return nil if numerator.nil? || divisor.nil? || divisor.to_f.zero?

          (numerator.to_f / divisor.to_f).round(2)
        end

        # "€ 1.2m", "€ 330k", "€ 950".
        def amount(value)
          value = value.to_f
          return "€ #{format('%.1f', value / 1_000_000)}m" if value.abs >= 1_000_000
          return "€ #{format('%.1f', value / 1000).sub(/\.0\z/, '')}k" if value.abs >= 1000

          "€ #{value.round}"
        end
      end
    end
  end
end
