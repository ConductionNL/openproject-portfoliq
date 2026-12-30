# frozen_string_literal: true

# A portfolio's lean budget per year, its guardrail per value stream and each train's share of its guardrail
# (change money-and-time). Fixed budgets stay OpenProject's.
class PlanniqLeanBudgets < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_lean_budgets do |t|
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.integer :year, null: false
      t.decimal :amount, precision: 15, scale: 2, null: false, default: 0
      t.timestamps
    end
    add_index :planniq_lean_budgets, %i[project_id year], unique: true

    create_table :planniq_guardrails do |t|
      t.references :lean_budget, null: false, foreign_key: { to_table: :planniq_lean_budgets, on_delete: :cascade }
      t.string :label, null: false
      t.decimal :amount, precision: 15, scale: 2, null: false, default: 0
      t.timestamps
    end

    create_table :planniq_train_shares do |t|
      t.references :lean_budget, null: false, foreign_key: { to_table: :planniq_lean_budgets, on_delete: :cascade }
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.decimal :percent, precision: 5, scale: 2, null: false, default: 0
      t.timestamps
    end
  end
end
