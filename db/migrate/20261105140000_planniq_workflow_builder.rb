# frozen_string_literal: true

# A workflow can be a draft (OpWorkflows: On, Draft, Off); a run can belong to a project without a work item, and can
# wait until a date.
class PlanniqWorkflowBuilder < ActiveRecord::Migration[7.1]
  def change
    add_column :planniq_workflows, :draft, :boolean, null: false, default: false
    add_reference :planniq_workflow_runs, :project, null: true, foreign_key: { on_delete: :nullify }
    add_column :planniq_workflow_runs, :wait_until, :date
  end
end
