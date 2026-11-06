# frozen_string_literal: true

# A test plan of a release (OpTests): its suites, and who signs it off by when.
class PlanniqTestPlans < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_test_plans do |t|
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.string :release
      t.string :sign_off
      t.date :sign_off_on
      t.jsonb :suites, null: false, default: []
      t.timestamps
    end
  end
end
