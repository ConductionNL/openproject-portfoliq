# frozen_string_literal: true

module Planniq
  # A portfolio, train or project that leads or contributes to a goal (change goals).
  class GoalLink < ::ApplicationRecord
    self.table_name = "planniq_goal_links"
    ROLES = %w[leads contributes].freeze

    belongs_to :work_package, class_name: "::WorkPackage"
    belongs_to :project, class_name: "::Project"

    validates :role, inclusion: { in: ROLES }
  end
end
