# frozen_string_literal: true

module Planniq
  # The ID of a work item as people say it; see OpenProject::Planniq::ItemKeys.
  class ItemKey < ::ApplicationRecord
    self.table_name = "planniq_item_keys"

    belongs_to :work_package, class_name: "::WorkPackage"
  end
end
