# frozen_string_literal: true

module Planniq
  # An owner's dated update of a goal with a status (change goals).
  class CheckIn < ::ApplicationRecord
    self.table_name = "planniq_check_ins"

    belongs_to :work_package, class_name: "::WorkPackage"
    belongs_to :user, class_name: "::User", optional: true

    validates :status, inclusion: { in: OpenProject::Planniq::Goals::STATUSES }
    validates :date, presence: true
    validates :text, length: { maximum: 2000 }
  end
end
