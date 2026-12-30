# frozen_string_literal: true

module Planniq
  # A deploy of a version to an environment, reported by a pipeline; production waits for approval (change delivery).
  class Deploy < ::ApplicationRecord
    self.table_name = "planniq_deploys"

    belongs_to :project, class_name: "::Project"
    belongs_to :work_package, class_name: "::WorkPackage", optional: true

    def to_rule = { environment:, version:, state:, at: updated_at }
  end
end
