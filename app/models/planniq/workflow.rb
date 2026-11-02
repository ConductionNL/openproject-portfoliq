# frozen_string_literal: true

module Planniq
  # A workflow (change workflows): its trigger and steps, as Flow reads them.
  class Workflow < ::ApplicationRecord
    self.table_name = "planniq_workflows"

    has_many :runs, class_name: "Planniq::WorkflowRun", dependent: :delete_all

    validates :name, presence: true, length: { maximum: 120 }
    validate { errors.add(:steps, OpenProject::Planniq::Flow.errors(steps).join("; ")) unless OpenProject::Planniq::Flow.valid?(steps) }
  end
end
