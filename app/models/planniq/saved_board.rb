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

    validates :name, presence: true, length: { maximum: 120 }
    validates :columns_by, inclusion: { in: BY }
    validates :lanes, inclusion: { in: LANES }
    validates :scope, format: { with: /\A(all|mine|p\d+)\z/ }
    validates :cards, inclusion: { in: OpenProject::Planniq::BoardFields::CARDS }

    scope :visible_to, ->(user) { where(user_id: user.id).or(where(shared: true)).order(:name) }

    def own?(user) = user_id == user.id
    def tab = "b#{id}"
  end
end
