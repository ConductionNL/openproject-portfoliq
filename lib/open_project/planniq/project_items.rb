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
      # A portfolio's own work (OpPortfolioWorkItems): goals with their key results, epics, requests for the portfolio
      # board, the risks and decisions the board owns, and any other work item of the portfolio itself.
      PORTFOLIO_VIEWS = %w[open goals epics requests risks].freeze
      PORTFOLIO_GROUPS = %w[goals epics requests risks other].freeze
      PORTFOLIO_TYPES = { "Goal" => "goals", "Key result" => "goals", "Epic" => "epics", "Request" => "requests",
                          "Risk" => "risks", "Decision" => "risks" }.freeze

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

      def portfolio_group(row) = PORTFOLIO_TYPES.fetch(row[:type], "other")

      # The open rows a portfolio's saved view shows: all of them, or one group.
      def portfolio_view(rows, name)
        rows = rows.reject { |row| row[:closed] }
        name == "open" ? rows : rows.select { |row| portfolio_group(row) == name }
      end

      # [[group, rows with :depth], ...] in PORTFOLIO_GROUPS order, empty groups left out. A key result follows its goal.
      def portfolio(rows)
        by = rows.group_by { |row| portfolio_group(row) }
        PORTFOLIO_GROUPS.filter_map do |group|
          list = by[group] || []
          if group == "goals"
            goals = list.select { |row| row[:type] == "Goal" }
            ids = goals.map { |row| row[:id] }
            list = goals.flat_map { |goal| [goal.merge(depth: 0)] + list.select { |row| row[:type] == "Key result" && row[:parent_id] == goal[:id] }.map { |row| row.merge(depth: 1) } } +
                   list.select { |row| row[:type] == "Key result" && !ids.include?(row[:parent_id]) }.map { |row| row.merge(depth: 0) }
          else
            list = list.map { |row| row.merge(depth: 0) }
          end
          [group, list] if list.any?
        end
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
