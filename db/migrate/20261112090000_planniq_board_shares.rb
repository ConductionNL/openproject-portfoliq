# frozen_string_literal: true

# A default board shared with people (12 November 2026, ADR 0039): the board as it was shared (its tab and its
# address: columns, rows, filter), from whom, to whom and in which role. It shows under Shared with you.
class PlanniqBoardShares < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_board_shares do |t|
      t.references :from_user, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :tab, null: false, default: "all"
      t.string :query, null: false, default: ""
      t.string :role, null: false, default: "view"
      t.timestamps
    end
    add_index :planniq_board_shares, %i[from_user_id user_id tab query], unique: true, name: "index_planniq_board_shares_unique"
  end
end
