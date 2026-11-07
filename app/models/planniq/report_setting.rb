# frozen_string_literal: true

module Planniq
  # A report of Finances: its owner, how often it goes to them, and when it last ran (see ReportRound).
  class ReportSetting < ::ApplicationRecord
    self.table_name = "planniq_report_settings"

    belongs_to :owner, class_name: "::User", optional: true

    validates :report, presence: true, uniqueness: true
    validates :schedule, inclusion: { in: OpenProject::Planniq::ReportRound::SCHEDULES }

    def self.for(report) = find_or_initialize_by(report: report.to_s)
  end
end
