# frozen_string_literal: true

module Planniq
  # A portfolio's lean budget for a year (change money-and-time), with a guardrail per value stream and each train's
  # share of its guardrail.
  class LeanBudget < ::ApplicationRecord
    self.table_name = "planniq_lean_budgets"

    belongs_to :project, class_name: "::Project"
    has_many :guardrails, class_name: "Planniq::Guardrail", dependent: :delete_all
    has_many :train_shares, class_name: "Planniq::TrainShare", dependent: :delete_all

    validates :year, numericality: { only_integer: true, greater_than: 2000 }
    validates :amount, numericality: { greater_than_or_equal_to: 0 }
  end
end
