# frozen_string_literal: true

module Planniq
  # A board built and saved on the global Boards page (10 November 2026, ADR 0039). Its owner may change and delete it;
  # a shared one shows to everyone, with the work items each person may see.
  class SavedBoard < ::ApplicationRecord
    self.table_name = "planniq_saved_boards"

    # Any field of work items or of projects (11 November 2026, BoardFields); cards says which.
    BY = OpenProject::Planniq::BoardFields::ALL
    LANES = (["none"] + OpenProject::Planniq::BoardFields::ALL).freeze

    belongs_to :user, class_name: "::User"
    # Shared with people (11 November 2026): view or edit; and a link, off, a flat page or for contributors.
    has_many :members, class_name: "Planniq::SavedBoardMember", dependent: :delete_all
    LINK_MODES = %w[off flat members].freeze
    validates :link_mode, inclusion: { in: LINK_MODES }

    validates :name, presence: true, length: { maximum: 120 }
    validates :columns_by, inclusion: { in: BY }
    validates :lanes, inclusion: { in: LANES }
    validates :scope, format: { with: /\A(all|mine|p\d+)\z/ }
    validates :cards, inclusion: { in: OpenProject::Planniq::BoardFields::CARDS }

    scope :visible_to, lambda { |user|
      where(user_id: user.id).or(where(shared: true)).or(where(id: SavedBoardMember.where(user_id: user.id).select(:saved_board_id))).order(:name)
    }

    def own?(user) = user_id == user.id
    def member(user) = members.find { |m| m.user_id == user.id }
    def editable_by?(user) = own?(user) || member(user)&.role == "edit"
    def token! = share_token.presence || tap { update_column(:share_token, SecureRandom.urlsafe_base64(18)) }.share_token
    def tab = "b#{id}"
  end
end
