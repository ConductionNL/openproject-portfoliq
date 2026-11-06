# frozen_string_literal: true

# A work item's ID as people say it (OpAdminTypes): G-1, KR-4.1, REQ-9, E-19. OpenProject's number stays underneath, so
# every link and mention keeps working.
class PlanniqItemKeys < ActiveRecord::Migration[7.1]
  def up
    create_table :planniq_item_keys do |t|
      t.references :work_package, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.string :prefix, null: false
      t.string :scope, null: false, default: ""
      t.integer :head
      t.integer :number, null: false
      t.string :key, null: false
      t.index :key
    end
    OpenProject::Planniq::ItemKeys.fill!
  end

  def down
    drop_table :planniq_item_keys
  end
end
