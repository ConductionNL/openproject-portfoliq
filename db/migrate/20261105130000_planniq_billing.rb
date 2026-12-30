# frozen_string_literal: true

# Customer billing and commitments (OpFinances): a project's contract with its invoices, and orders placed but not yet
# invoiced, which count in the forecast.
class PlanniqBilling < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_contracts do |t|
      t.references :project, null: false, index: true, foreign_key: { on_delete: :cascade }
      t.string :customer, null: false
      t.string :kind, null: false, default: "fixed"
      t.integer :milestones, null: false, default: 0
      t.decimal :value, precision: 12, scale: 2, null: false, default: 0
      t.decimal :unbilled, precision: 12, scale: 2, null: false, default: 0
      t.string :next_invoice
      t.timestamps
    end
    create_table :planniq_invoices do |t|
      t.references :contract, null: false, index: true, foreign_key: { to_table: :planniq_contracts, on_delete: :cascade }
      t.string :number
      t.date :issued_on, null: false
      t.date :due_on
      t.decimal :amount, precision: 12, scale: 2, null: false
      t.date :paid_on
      t.timestamps
    end
    create_table :planniq_commitments do |t|
      t.references :project, null: false, index: true, foreign_key: { on_delete: :cascade }
      t.string :number, null: false
      t.string :supplier, null: false
      t.decimal :amount, precision: 12, scale: 2, null: false
      t.string :expected
      t.date :invoiced_on
      t.timestamps
    end
  end
end
