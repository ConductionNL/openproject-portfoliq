# frozen_string_literal: true

module Planniq
  # A change to a running sprint (change trains-and-pi, OpEcSprintChange): extend, shorten or move by working days. It
  # changes the sprint's dates only when the train's RTE approves it.
  class SprintChange < ::ApplicationRecord
    self.table_name = "planniq_sprint_changes"
    STATES = %w[proposed approved declined].freeze

    belongs_to :program_increment, class_name: "Planniq::ProgramIncrement", optional: true
    belongs_to :sprint, class_name: "::Sprint"
    belongs_to :work_package, class_name: "::WorkPackage", optional: true
    belongs_to :requested_by, class_name: "::User", optional: true
    belongs_to :decided_by, class_name: "::User", optional: true

    validates :kind, inclusion: { in: OpenProject::Planniq::Pi::KINDS }
    validates :state, inclusion: { in: STATES }
    validates :days, numericality: { only_integer: true, other_than: 0 }

    def proposed? = state == "proposed"
  end
end
