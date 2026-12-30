# frozen_string_literal: true

module Planniq
  # A person's onboarding (change onboarding): the tour's step and whether it is started or done.
  class OnboardingState < ::ApplicationRecord
    self.table_name = "planniq_onboardings"

    belongs_to :user, class_name: "::User"

    def self.for(user) = find_or_initialize_by(user_id: user.id)

    def to_rule = { step:, started:, done: }
  end
end
