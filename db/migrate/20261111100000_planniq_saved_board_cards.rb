# frozen_string_literal: true

# What the cards of a saved board are (11 November 2026, ADR 0039): work items or projects.
class PlanniqSavedBoardCards < ActiveRecord::Migration[7.1]
  def change
    add_column :planniq_saved_boards, :cards, :string, null: false, default: "items"
  end
end
