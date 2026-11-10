# frozen_string_literal: true

# Boards you build and save on the global Boards page (10 November 2026, ADR 0039): a name, the work it holds (all
# projects, your work, or a portfolio, program or train with what is under it), what the columns are by, the swimlanes,
# whether others see it, and a star.
class PlanniqSavedBoards < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_saved_boards do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.string :scope, null: false, default: "all"
      t.string :columns_by, null: false, default: "status"
      t.string :lanes, null: false, default: "none"
      t.boolean :shared, null: false, default: false
      t.boolean :favourite, null: false, default: false
      t.timestamps
    end
  end
end
