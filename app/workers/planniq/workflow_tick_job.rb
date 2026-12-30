# frozen_string_literal: true

module Planniq
  # The daily round of Workflows, at 08:00: waits that are over, dates, budgets and the ends of PIs and sprints.
  class WorkflowTickJob < ::ApplicationJob
    def perform = OpenProject::Planniq::WorkflowsPage.tick!
  end
end
