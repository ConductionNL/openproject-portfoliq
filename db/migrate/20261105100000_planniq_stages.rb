# frozen_string_literal: true

# The stages of an Agifall project (OpProjectAgifall): dates, what the stage delivers and the tolerances the project
# board sets. A sprint belongs to the stage its start date falls in.
class PlanniqStages < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_stages do |t|
      t.references :project, null: false, index: true, foreign_key: { on_delete: :cascade }
      t.integer :position, null: false, default: 0
      t.string :name, null: false
      t.string :delivers
      t.date :starts_on
      t.date :ends_on
      t.date :closed_on
      t.integer :tolerance_days, null: false, default: 0
      t.integer :tolerance_percent, null: false, default: 0
      t.decimal :budget, precision: 12, scale: 2
      t.decimal :actual_cost, precision: 12, scale: 2
      t.decimal :forecast_cost, precision: 12, scale: 2
      t.timestamps
    end
  end
end
