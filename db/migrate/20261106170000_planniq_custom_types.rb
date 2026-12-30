# frozen_string_literal: true

# What OpenProject does not keep about a type made under Administration (OpAdminTypes): its ID prefix, its group and
# where it sits. The type itself, its colour and its workflow are OpenProject's.
class PlanniqCustomTypes < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_custom_types do |t|
      t.references :type, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.string :prefix, null: false
      t.string :group, null: false
      t.string :what
      t.string :under
      t.string :holds
      t.timestamps
      t.index :prefix, unique: true
    end
  end
end
