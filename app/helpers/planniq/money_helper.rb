# frozen_string_literal: true

module Planniq
  # Amounts, budget bars and the state of a forecast (change money-and-time). Only markup and class names.
  module MoneyHelper
    def planniq_euro(value) = OpenProject::Planniq::Money.amount(value)

    def planniq_money_state(state)
      return "–" if state == :none

      tag.span(t("planniq.money.states.#{state}"), class: "planniq-status planniq-status--#{{ ok: 'on-track', amber: 'at-risk', red: 'off-track' }[state]}")
    end

    # A bar of spent (and forecast) against a budget.
    def planniq_budget_bar(spent, budget, forecast = nil)
      return "–" unless budget.to_f.positive?

      spent_pct = [spent.to_f / budget * 100, 100].min.round
      forecast_pct = forecast ? [forecast.to_f / budget * 100, 100].min.round : nil
      tag.span(class: ["planniq-budget", ("planniq-budget--over" if forecast.to_f > budget.to_f)], role: "img",
               "aria-label": t("planniq.money.bar", spent: planniq_euro(spent), budget: planniq_euro(budget))) do
        safe_join([(tag.span(class: "planniq-budget__forecast", style: "width: #{forecast_pct}%") if forecast_pct),
                   tag.span(class: "planniq-budget__spent", style: "width: #{spent_pct}%")].compact)
      end
    end

    def planniq_ratio(value) = value.nil? ? "–" : format("%.2f", value)
  end
end
