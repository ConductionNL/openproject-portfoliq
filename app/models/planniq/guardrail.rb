# frozen_string_literal: true

module Planniq
  # The part of a lean budget a train directly under the portfolio may spend (change money-and-time; per train since
  # 8 November 2026, ADR 0014). Its label is the train's name.
  class Guardrail < ::ApplicationRecord
    self.table_name = "planniq_guardrails"

    belongs_to :lean_budget, class_name: "Planniq::LeanBudget"

    validates :label, presence: true
    validates :amount, numericality: { greater_than_or_equal_to: 0 }
  end
end
