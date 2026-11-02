# frozen_string_literal: true

module Planniq
  # A request of the service desk (change service-desk) next to its work item.
  class DeskRequest < ::ApplicationRecord
    self.table_name = "planniq_desk_requests"

    belongs_to :work_package, class_name: "::WorkPackage"
    belongs_to :requester, class_name: "::User", optional: true
    belongs_to :solved_by, class_name: "::WorkPackage", optional: true

    validates :channel, inclusion: { in: OpenProject::Planniq::Desk::CHANNELS }
  end
end
