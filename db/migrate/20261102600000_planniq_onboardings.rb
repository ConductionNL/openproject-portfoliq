# frozen_string_literal: true

# Where a person stands in onboarding (change onboarding): the tour's step, whether they started or ended it, and
# when they opened their project's Ways of working.
class PlanniqOnboardings < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_onboardings do |t|
      t.references :user, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.integer :step, null: false, default: 0
      t.boolean :started, null: false, default: false
      t.boolean :done, null: false, default: false
      t.datetime :ways_read_at
      t.timestamps
    end
  end
end
