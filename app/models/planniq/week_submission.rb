# frozen_string_literal: true

module Planniq
  # A person's week of hours on a project, handed in to its lead (OpTimeCosts).
  class WeekSubmission < ::ApplicationRecord
    self.table_name = "planniq_week_submissions"
    STATES = %w[submitted approved returned].freeze

    belongs_to :project, class_name: "::Project"
    belongs_to :user, class_name: "::User"

    validates :state, inclusion: { in: STATES }
  end
end
