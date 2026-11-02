# frozen_string_literal: true

module Planniq
  # One run of a workflow on a work item (change workflows): running, waiting at an approval, done or stopped.
  class WorkflowRun < ::ApplicationRecord
    self.table_name = "planniq_workflow_runs"

    belongs_to :workflow, class_name: "Planniq::Workflow"
    belongs_to :work_package, class_name: "::WorkPackage", optional: true
  end
end
