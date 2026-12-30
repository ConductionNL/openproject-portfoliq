# frozen_string_literal: true

module Planniq
  # A test plan of a release: suites of test cases, and who signs it off by when (OpTests).
  class TestPlan < ::ApplicationRecord
    self.table_name = "planniq_test_plans"

    belongs_to :project, class_name: "::Project"

    validates :name, presence: true
  end
end
