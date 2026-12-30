# frozen_string_literal: true

module Planniq
  # A train's share of its value stream's guardrail, in percent (change money-and-time).
  class TrainShare < ::ApplicationRecord
    self.table_name = "planniq_train_shares"

    belongs_to :lean_budget, class_name: "Planniq::LeanBudget"
    belongs_to :project, class_name: "::Project"

    validates :percent, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  end
end
