# frozen_string_literal: true

# A person's simulation on a simulation server (ADR 0041).
class PlanniqSimRuns < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_sim_runs do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :project, null: true, foreign_key: { on_delete: :nullify }
      t.string :scenario, null: false
      t.integer :version, null: false, default: 1
      t.integer :day, null: false, default: 0
      t.string :state, null: false, default: "running"
      t.jsonb :results, null: false, default: {}
      t.jsonb :choices, null: false, default: {}
      t.datetime :last_at
      t.timestamps
    end
  end
end
