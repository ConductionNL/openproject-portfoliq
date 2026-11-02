# frozen_string_literal: true

module Planniq
  # A person's what-if scenario on Timelines (change timelines): { project_id => days } it moves projects by.
  class TimelineScenario < ::ApplicationRecord
    self.table_name = "planniq_timeline_scenarios"

    belongs_to :user, class_name: "::User"

    validates :name, presence: true, length: { maximum: 120 }
  end
end
