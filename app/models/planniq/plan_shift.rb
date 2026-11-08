# frozen_string_literal: true

module Planniq
  # Planned hours moved from one day to another in My hours (change resources).
  class PlanShift < ::ApplicationRecord
    self.table_name = "planniq_plan_shifts"

    belongs_to :user, class_name: "::User"
    belongs_to :project, class_name: "::Project"

    validates :from_date, :to_date, presence: true
    validates :hours, numericality: { greater_than: 0, less_than_or_equal_to: 24 }
  end
end
