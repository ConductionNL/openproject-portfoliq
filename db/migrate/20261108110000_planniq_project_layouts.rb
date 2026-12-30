# frozen_string_literal: true

# A person's widgets on a project's Overview (OpProjectOverview): [{ "key" => widget, "size" => size }] per project.
class PlanniqProjectLayouts < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_project_layouts do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.jsonb :layout, null: false, default: []
      t.timestamps
    end
    add_index :planniq_project_layouts, %i[user_id project_id], unique: true
  end
end
