# frozen_string_literal: true

# A saved board keeps its filter too (10 November 2026, ADR 0039): per facet the values switched off.
class PlanniqSavedBoardFilters < ActiveRecord::Migration[7.1]
  def change
    add_column :planniq_saved_boards, :filters, :jsonb, null: false, default: {}
  end
end
