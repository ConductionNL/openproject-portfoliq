# frozen_string_literal: true

module Planniq
  # A test case in a suite of a project (change delivery).
  class TestCase < ::ApplicationRecord
    self.table_name = "planniq_test_cases"

    belongs_to :project, class_name: "::Project"
    has_many :results, class_name: "Planniq::TestResult", dependent: :delete_all
  end
end
