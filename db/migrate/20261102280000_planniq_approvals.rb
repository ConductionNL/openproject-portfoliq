# frozen_string_literal: true

# The chain of approvers of a decision (change decisions-intake): each approver's step in order, its outcome and
# comment; and, for a phase gate, the phase it closes.
class PlanniqApprovals < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_approvals do |t|
      t.references :work_package, null: false, index: true, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.integer :position, null: false, default: 1
      t.string :state, null: false, default: "pending"
      t.text :comment
      t.datetime :decided_at
      t.references :phase, null: true, foreign_key: { to_table: :project_phases, on_delete: :nullify }
      t.timestamps
    end
  end
end
