# frozen_string_literal: true

# Workflows and their runs (change workflows): a workflow is a trigger and a graph of steps; a run of it on a work
# item keeps where it stands and what it did.
class PlanniqWorkflows < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_workflows do |t|
      t.string :name, null: false
      t.boolean :active, null: false, default: true
      t.jsonb :trigger, null: false, default: {}
      t.jsonb :steps, null: false, default: []
      t.timestamps
    end

    create_table :planniq_workflow_runs do |t|
      t.references :workflow, null: false, foreign_key: { to_table: :planniq_workflows, on_delete: :cascade }
      t.references :work_package, null: true, foreign_key: { on_delete: :nullify }
      t.string :state, null: false, default: "running"
      t.jsonb :path, null: false, default: [0]
      t.jsonb :log, null: false, default: []
      t.timestamps
    end
  end
end
