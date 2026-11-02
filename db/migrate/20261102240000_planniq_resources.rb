# frozen_string_literal: true

# Resource management (change resources): people's own availability and time off, and the hours allocated to
# projects, also to open roles (OpenProject's placeholder users).
class PlanniqResources < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_availabilities do |t|
      t.references :user, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.decimal :contract_hours, precision: 5, scale: 1, null: false, default: 40
      t.decimal :preferred_hours, precision: 5, scale: 1
      t.integer :max_on_one
      t.text :note
      t.timestamps
    end

    create_table :planniq_time_off do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.date :from_date, null: false
      t.date :to_date, null: false
      t.string :note
      t.timestamps
    end

    create_table :planniq_allocations do |t|
      t.references :principal, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.references :work_package, null: true, foreign_key: { on_delete: :nullify }
      t.decimal :hours, precision: 5, scale: 1, null: false
      t.date :from_date
      t.date :to_date
      t.string :role
      t.timestamps
    end
  end
end
