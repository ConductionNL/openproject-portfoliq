# frozen_string_literal: true

module Planniq
  # A person's mood of one day (Home's How are we feeling today?). One per person per day; it can change that day.
  class Mood < ::ApplicationRecord
    self.table_name = "planniq_moods"

    MOODS = %w[great good okay low stressed].freeze

    belongs_to :user, class_name: "::User"

    validates :mood, inclusion: { in: MOODS }
    validates :day, presence: true

    # 5 for great to 1 for stressed.
    def self.score(mood) = 5 - MOODS.index(mood.to_s).to_i
  end
end
