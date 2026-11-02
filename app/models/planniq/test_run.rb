# frozen_string_literal: true

module Planniq
  # A test run, manual or reported by a pipeline (change delivery).
  class TestRun < ::ApplicationRecord
    self.table_name = "planniq_test_runs"

    belongs_to :project, class_name: "::Project"
    belongs_to :user, class_name: "::User", optional: true
    has_many :results, class_name: "Planniq::TestResult", foreign_key: :run_id, dependent: :delete_all
  end
end
