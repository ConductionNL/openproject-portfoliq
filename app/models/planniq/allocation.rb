# frozen_string_literal: true

module Planniq
  # Hours a week of a person, or of an open role (a placeholder user), on a project (change resources).
  class Allocation < ::ApplicationRecord
    self.table_name = "planniq_allocations"

    belongs_to :principal, class_name: "::Principal"
    belongs_to :project, class_name: "::Project"
    belongs_to :work_package, class_name: "::WorkPackage", optional: true

    validates :hours, numericality: { greater_than: 0, less_than_or_equal_to: 80 }
    validate { errors.add(:to_date, :invalid) if from_date && to_date && to_date < from_date }

    def to_rule = { project_id:, hours: hours.to_f, from: from_date, to: to_date }
  end
end
