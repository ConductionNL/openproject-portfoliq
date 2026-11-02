# frozen_string_literal: true

# Delivery (change delivery): deploys that a pipeline reports and that wait for approval before production, and the
# test cases, runs and results that planniq keeps.
class PlanniqDelivery < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_deploys do |t|
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.string :version, null: false
      t.string :environment, null: false
      t.string :state, null: false, default: "waiting"
      t.string :run_url
      t.references :work_package, null: true, foreign_key: { on_delete: :nullify }
      t.timestamps
    end

    create_table :planniq_test_cases do |t|
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.string :suite, null: false
      t.string :title, null: false
      t.text :steps
      t.timestamps
    end

    create_table :planniq_test_runs do |t|
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.string :source, null: false, default: "manual"
      t.references :user, null: true, foreign_key: { on_delete: :nullify }
      t.timestamps
    end

    create_table :planniq_test_results do |t|
      t.references :run, null: false, foreign_key: { to_table: :planniq_test_runs, on_delete: :cascade }
      t.references :test_case, null: false, foreign_key: { to_table: :planniq_test_cases, on_delete: :cascade }
      t.string :state, null: false
      t.text :note
      t.references :bug, null: true, foreign_key: { to_table: :work_packages, on_delete: :nullify }
      t.timestamps
    end
    add_index :planniq_test_results, %i[run_id test_case_id], unique: true
  end
end
