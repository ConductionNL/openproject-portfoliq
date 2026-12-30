# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The demo's dates run from the week it was seeded. After a while they age: sprints end, service desk times run out,
    # milestones go overdue. This moves every planning date of the demo forward to this week, in whole weeks so that
    # weekdays, weekly meetings and Mondays stay as they were. Moments that only record what happened (created at,
    # updated at) stay. rake planniq:demo_refresh.
    module DemoClock
      SETTING = "demo_week"
      # table => its planning dates and moments.
      COLUMNS = {
        "work_packages" => %w[start_date due_date], "project_phases" => %w[start_date finish_date],
        "sprints" => %w[start_date finish_date started_at completed_at], "versions" => %w[start_date effective_date],
        "meetings" => %w[start_time], "time_entries" => %w[spent_on], "cost_entries" => %w[spent_on],
        "budgets" => %w[fixed_date], "planniq_allocations" => %w[from_date to_date], "planniq_approvals" => %w[decided_at],
        "planniq_check_ins" => %w[date], "planniq_checkpoints" => %w[reported_on], "planniq_commitments" => %w[invoiced_on],
        "planniq_invoices" => %w[issued_on due_on paid_on], "planniq_program_increments" => %w[start_date],
        "planniq_sprint_changes" => %w[decided_at], "planniq_stages" => %w[starts_on ends_on closed_on],
        "planniq_test_plans" => %w[sign_off_on], "planniq_time_off" => %w[from_date to_date],
        "planniq_week_submissions" => %w[monday], "planniq_workflow_runs" => %w[wait_until]
      }.freeze

      # Rows that stay: a recurring meeting's occurrences belong to their series, which makes the next ones itself; moving
      # them would put two occurrences on one moment.
      ONLY = { "meetings" => "recurring_meeting_id IS NULL" }.freeze

      # Whole weeks from the Monday of one date to the Monday of another.
      def self.weeks_between(from, to)
        monday = ->(date) { date - ((date.wday - 1) % 7) }
        ((monday.call(to) - monday.call(from)).to_i / 7)
      end

      # Needs Rails. Answers the number of weeks moved.
      def self.refresh!(weeks: nil, today: Date.current)
        settings = Attributes.read
        known = settings[SETTING].presence && Date.parse(settings[SETTING])
        weeks = weeks.nil? ? (known ? weeks_between(known, today) : 0) : weeks.to_i
        if weeks.positive?
          connection = ::ActiveRecord::Base.connection
          # All of it or none of it.
          connection.transaction do
            COLUMNS.each do |table, columns|
              next unless connection.table_exists?(table)

              present = columns & connection.columns(table).map(&:name)
              next if present.empty?

              sql = present.map { |c| "#{connection.quote_column_name(c)} = #{connection.quote_column_name(c)} + interval '#{weeks * 7} days'" }.join(", ")
              only = ONLY[table] && connection.column_exists?(table, ONLY[table].split.first) ? " WHERE #{ONLY[table]}" : ""
              connection.execute("UPDATE #{connection.quote_table_name(table)} SET #{sql}#{only}")
            end
            reset_desk
          end
        end
        stamp!(today)
        weeks
      end

      def self.stamp!(today = Date.current)
        settings = Attributes.read
        settings[SETTING] = today.iso8601
        Setting.plugin_openproject_planniq = settings
      end

      def self.reset_desk
        file = File.expand_path("../../../db/demo/service_desk.yml", __dir__)
        return unless File.exist?(file) && ::Project.exists?(identifier: DeskPage::PROJECT)

        DeskPage.reset_demo_due!(YAML.safe_load_file(file)["requests"])
      end
    end
  end
end
