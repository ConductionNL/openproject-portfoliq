# frozen_string_literal: true

# Sharing a saved board (11 November 2026, ADR 0039): people on the instance who may view or edit it, and a link that
# is off, a flat page anyone with it may open, or a way in for contributors with an account.
class PlanniqSavedBoardSharing < ActiveRecord::Migration[7.1]
  def change
    add_column :planniq_saved_boards, :link_mode, :string, null: false, default: "off"
    add_column :planniq_saved_boards, :share_token, :string
    add_index :planniq_saved_boards, :share_token, unique: true

    create_table :planniq_saved_board_members do |t|
      t.references :saved_board, null: false, foreign_key: { to_table: :planniq_saved_boards, on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :role, null: false, default: "view"
      t.timestamps
    end
    add_index :planniq_saved_board_members, %i[saved_board_id user_id], unique: true
  end
end
