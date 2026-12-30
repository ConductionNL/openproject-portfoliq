# frozen_string_literal: true

module Planniq
  # A person a saved board is shared with (11 November 2026, ADR 0039): view sees it, edit may also change it.
  class SavedBoardMember < ::ApplicationRecord
    self.table_name = "planniq_saved_board_members"
    ROLES = %w[view edit].freeze

    belongs_to :saved_board, class_name: "Planniq::SavedBoard"
    belongs_to :user, class_name: "::User"

    validates :role, inclusion: { in: ROLES }
  end
end
