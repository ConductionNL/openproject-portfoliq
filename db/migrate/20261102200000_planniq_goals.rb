# frozen_string_literal: true

# What planniq keeps for strategic goals (change goals): the owners' check-ins, and the portfolios, trains and
# projects a goal is linked to. The goals and key results themselves are OpenProject work items.
class PlanniqGoals < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_check_ins do |t|
      t.references :work_package, null: false, index: true, foreign_key: { on_delete: :cascade }
      t.references :user, null: true, foreign_key: { on_delete: :nullify }
      t.date :date, null: false
      t.string :status, null: false
      t.text :text
      t.timestamps
    end

    create_table :planniq_goal_links do |t|
      t.references :work_package, null: false, foreign_key: { on_delete: :cascade }
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.string :role, null: false, default: "contributes"
      t.timestamps
    end
    add_index :planniq_goal_links, %i[work_package_id project_id], unique: true
  end
end
