# frozen_string_literal: true

# How a saved board shows its rows (bars on top or a column on the side) and whether it draws its dependencies
# (11 November 2026, ADR 0039).
class PlanniqSavedBoardRowsAndDeps < ActiveRecord::Migration[7.1]
  def change
    add_column :planniq_saved_boards, :row_style, :string, null: false, default: "side"
    add_column :planniq_saved_boards, :dependencies, :boolean, null: false, default: false
  end
end
