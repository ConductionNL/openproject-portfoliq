# frozen_string_literal: true

module Planniq
  # One approver's step in a decision's chain (change decisions-intake). A step of a phase gate names the phase.
  class Approval < ::ApplicationRecord
    self.table_name = "planniq_approvals"
    STATES = %w[pending approved changes rejected].freeze

    belongs_to :work_package, class_name: "::WorkPackage"
    belongs_to :user, class_name: "::User"
    belongs_to :phase, class_name: "::Project::Phase", optional: true

    validates :state, inclusion: { in: STATES }

    def to_rule = { id:, user_id:, position:, state: }
  end
end
