# frozen_string_literal: true

# Report dashboards (change reports): a grid of report widgets, a person's own or shared with everyone or with the
# members of a project.
class PlanniqDashboards < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_dashboards do |t|
      t.string :name, null: false
      t.references :user, null: true, foreign_key: { on_delete: :cascade }
      t.references :project, null: true, foreign_key: { on_delete: :cascade }
      t.boolean :shared, null: false, default: false
      t.jsonb :layout, null: false, default: []
      t.timestamps
    end
  end
end
