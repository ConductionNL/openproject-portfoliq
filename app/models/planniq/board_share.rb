# frozen_string_literal: true

module Planniq
  # A default board shared with someone as it was then (12 November 2026, ADR 0039).
  class BoardShare < ::ApplicationRecord
    self.table_name = "planniq_board_shares"
    TABS = %w[all projects program portfolio boards].freeze

    belongs_to :from_user, class_name: "::User"
    belongs_to :user, class_name: "::User"

    validates :tab, inclusion: { in: TABS }
    validates :role, inclusion: { in: SavedBoardMember::ROLES }

    # The address it opens: the board with the columns, rows and filter it had.
    def path = "/boards?#{[query.presence, ("tab=#{tab}" unless tab == "all")].compact.join("&")}"
  end
end
