# frozen_string_literal: true

module Planniq
  # A person's fist of five at PI planning (change trains-and-pi).
  class ConfidenceVote < ::ApplicationRecord
    self.table_name = "planniq_confidence_votes"

    belongs_to :program_increment, class_name: "Planniq::ProgramIncrement"
    belongs_to :user, class_name: "::User"

    validates :vote, inclusion: { in: 1..5 }
  end
end
