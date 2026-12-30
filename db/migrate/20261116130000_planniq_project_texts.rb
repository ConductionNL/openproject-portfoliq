# frozen_string_literal: true

# A person's own text on a project's Overview (the Text widget, 16 November 2026, design-system ADR 0039).
class PlanniqProjectTexts < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_project_texts do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.text :body
      t.timestamps
    end
    add_index :planniq_project_texts, %i[user_id project_id], unique: true
  end
end
