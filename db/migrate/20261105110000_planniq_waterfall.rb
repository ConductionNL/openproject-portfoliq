# frozen_string_literal: true

# A PRINCE2 project (OpProjectWaterfall): how far a stage is and its gate, and the weekly checkpoint reports of its work
# packages. The six tolerances are lines of the project's register.
class PlanniqWaterfall < ActiveRecord::Migration[7.1]
  def change
    add_column :planniq_stages, :progress, :integer, null: false, default: 0
    add_column :planniq_stages, :gate, :string
    create_table :planniq_checkpoints do |t|
      t.references :project, null: false, index: true, foreign_key: { on_delete: :cascade }
      t.string :package, null: false
      t.date :reported_on, null: false
      t.text :done
      t.text :next_work
      t.text :issues
      t.string :author
      t.string :tolerance
      t.boolean :warning, null: false, default: false
      t.timestamps
    end
  end
end
