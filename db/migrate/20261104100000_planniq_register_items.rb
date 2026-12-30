# frozen_string_literal: true

# What a project or program keeps on its overview (OpProjectPm2, OpProgramme): benefits, the phase-exit checklist,
# artefacts, dependencies and who sits on its board.
class PlanniqRegisterItems < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_register_items do |t|
      t.references :project, null: false, index: true, foreign_key: { on_delete: :cascade }
      t.string :kind, null: false
      t.string :name, null: false
      t.string :detail
      t.string :note
      t.string :state
      t.integer :position, null: false, default: 0
      t.timestamps
    end
  end
end
