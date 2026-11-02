# frozen_string_literal: true

# Each person's Home (change home): the widgets in their order and size, and whether Simple mode is on.
class PlanniqHomeLayouts < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_home_layouts do |t|
      t.references :user, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.jsonb :layout, null: false, default: []
      t.boolean :simple, null: false, default: false
      t.timestamps
    end
  end
end
