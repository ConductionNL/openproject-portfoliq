# frozen_string_literal: true

# A service desk request (change service-desk): the work item it is, who asked and how, when its service level is due,
# its votes, and the work item that solves it.
class PlanniqDeskRequests < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_desk_requests do |t|
      t.references :work_package, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.references :requester, null: true, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :requester_name
      t.string :channel, null: false, default: "portal"
      t.datetime :due_at, null: false
      t.integer :votes, null: false, default: 0
      t.references :solved_by, null: true, foreign_key: { to_table: :work_packages, on_delete: :nullify }
      t.timestamps
    end
  end
end
