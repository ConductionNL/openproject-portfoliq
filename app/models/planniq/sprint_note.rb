# frozen_string_literal: true

module Planniq
  # Capacity, goal met and the retrospective action of one of OpenProject's sprints (change boards-backlogs-teams).
  class SprintNote < ::ApplicationRecord
    self.table_name = "planniq_sprint_notes"

    belongs_to :sprint, class_name: "::Sprint"

    validates :capacity, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
    validates :retro_action, length: { maximum: 500 }

    def self.for(sprint) = find_or_initialize_by(sprint:)
  end
end
