# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The round of the scheduled reports of Finances: weekly on Monday, monthly on the first. Each goes to its owner and
    # shows what the owner may see. A report that went out today does not go again.
    module ReportRound
      SCHEDULES = ["", "weekly", "monthly"].freeze

      def self.due?(schedule, today, sent_on = nil)
        return false if sent_on == today

        case schedule.to_s
        when "weekly" then today.monday?
        when "monthly" then today.day == 1
        else false
        end
      end

      # Needs Rails.
      def self.run!(today: Date.today)
        ::Planniq::ReportSetting.where.not(schedule: "", owner_id: nil).includes(:owner).select { |s| due?(s.schedule, today, s.last_sent_on) }.count do |setting|
          user = setting.owner
          next false unless user&.active?

          result = User.execute_as(user) { FinanceReports.run(setting.report, MoneyPages.finances(user, year: today.year), user, today:) }
          next false unless result

          ::Planniq::ReportMailer.report(user, setting.report, result).deliver_now
          setting.update!(last_run_at: Time.current, last_sent_on: today)
          true
        end
      end
    end
  end
end
