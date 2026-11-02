# frozen_string_literal: true

module Planniq
  # Days a person is away (change resources).
  class TimeOff < ::ApplicationRecord
    self.table_name = "planniq_time_off"

    belongs_to :user, class_name: "::User"

    validates :from_date, :to_date, presence: true
    validate { errors.add(:to_date, :invalid) if from_date && to_date && to_date < from_date }
  end
end
