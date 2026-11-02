# frozen_string_literal: true

module Planniq
  # What a person tells planners (change resources): contract hours a week, preferred hours, the most on one project
  # in percent and a note.
  class Availability < ::ApplicationRecord
    self.table_name = "planniq_availabilities"

    belongs_to :user, class_name: "::User"

    validates :contract_hours, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 80 }
    validates :max_on_one, numericality: { greater_than: 0, less_than_or_equal_to: 100 }, allow_nil: true

    def self.for(user) = find_or_initialize_by(user_id: user.id)
  end
end
