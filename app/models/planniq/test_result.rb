# frozen_string_literal: true

module Planniq
  # The result of a case in a run; a failed case can open a bug (change delivery).
  class TestResult < ::ApplicationRecord
    self.table_name = "planniq_test_results"

    belongs_to :run, class_name: "Planniq::TestRun"
    belongs_to :test_case, class_name: "Planniq::TestCase"
    belongs_to :bug, class_name: "::WorkPackage", optional: true
  end
end
