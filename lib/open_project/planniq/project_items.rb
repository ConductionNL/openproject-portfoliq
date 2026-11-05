# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # A project's work items as OpWorkPackages and OpSolutionTrainWorkItems draw them: pills for what shows, then the
    # items grouped by status, or by type with children under their parent on a solution train. The sums are plain Ruby;
    # the rows are hashes { id:, type:, subject:, status:, closed:, assignee_id:, due:, parent_id: }.
    module ProjectItems
      VIEWS = %w[open mine due_this_week].freeze
      TRAIN_TYPES = { "Epic" => :epics, "Capability" => :epics, "Risk" => :risks }.freeze

      module_function

      def view(rows, name, user_id:, today: Date.today)
        rows = rows.reject { |row| row[:closed] }
        case name
        when "mine" then rows.select { |row| row[:assignee_id] == user_id }
        when "due_this_week"
          monday = today - (today.cwday - 1)
          rows.select { |row| row[:due] && row[:due].between?(monday, monday + 6) }
        else rows
        end
      end

      # [[status, rows], ...] with the statuses in the order given, then any other.
      def by_status(rows, order:)
        groups = rows.group_by { |row| row[:status] }
        known = order.select { |name| groups.key?(name) }
        (known + (groups.keys - known).sort).map { |name| [name, groups[name]] }
      end

      # A solution train's own level: { epics: [rows, with :depth], risks: [rows] }. A capability follows its epic.
      def train(rows)
        own = rows.select { |row| TRAIN_TYPES.key?(row[:type]) }
        epics = own.select { |row| row[:type] == "Epic" }
        ids = epics.map { |row| row[:id] }
        list = epics.flat_map do |epic|
          [epic.merge(depth: 0)] + own.select { |row| row[:type] == "Capability" && row[:parent_id] == epic[:id] }.map { |row| row.merge(depth: 1) }
        end
        loose = own.select { |row| row[:type] == "Capability" && !ids.include?(row[:parent_id]) }.map { |row| row.merge(depth: 0) }
        { epics: list + loose, risks: own.select { |row| row[:type] == "Risk" } }
      end
    end
  end
end
