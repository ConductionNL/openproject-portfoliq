# frozen_string_literal: true

module OpenProject
  module Planniq
    # The fields a board on the global Boards page can have as its columns, its rows and its filter (11 November 2026,
    # ADR 0039): of work items and of projects. value(card, field) is what a card shows for a field; order(field) the
    # order of the values where they have one. A program board is work items, filter type Feature, columns version (the
    # sprint a work item is in; OpenProject 17 has sprints, not versions), rows team.
    module BoardFields
      ITEM = %w[status type assignee project team train portfolio pi version priority due].freeze
      PROJECT = %w[pstatus kind way portfolio].freeze
      CARDS = %w[items projects].freeze
      ALL = (ITEM + PROJECT).uniq.freeze
      DUE = %w[overdue this_week next_week later no_date].freeze
      PRIORITY = %w[Immediate Urgent High Normal Low].freeze

      module_function

      def fields(cards) = cards.to_s == "projects" ? PROJECT : ITEM
      def valid?(cards, field) = fields(cards).include?(field.to_s)

      # A work item card (Agile::Card) or a project row (AgilePages.projects_board) and a field: the value it shows.
      def value(card, field, today: Date.today)
        return card.status.presence || I18n.t("planniq.agile.not_set") if field.to_s == "status" && !card.is_a?(Hash)

        v = if card.is_a?(Hash) then project_value(card, field)
            else item_value(card, field, today)
            end
        v.presence || I18n.t("planniq.agile.not_set")
      end

      def item_value(card, field, today)
        case field.to_s
        when "status" then card.status
        when "type" then card.type
        when "assignee" then card.assignee_name
        when "project" then card.project_name
        when "team" then card.team
        # Outside every release train (11 November 2026): named, not "not set".
        when "train" then card.train.presence || I18n.t("planniq.agile.saved.no_train")
        # Program increments (12 November 2026): the PI of the sprint, else of the due date.
        when "pi" then card.pi.presence || I18n.t("planniq.agile.saved.no_pi")
        when "portfolio" then card.portfolio
        when "version" then card.version
        when "priority" then card.priority
        when "due" then I18n.t("planniq.agile.saved.due.#{due_group(card.due, today)}")
        end
      end

      def project_value(row, field)
        case field.to_s
        when "pstatus" then ProjectRows::STATUS[row[:status]]
        when "kind" then I18n.t("planniq.kinds.#{row[:kind]}", default: row[:kind].to_s.humanize)
        when "way" then row[:way]
        when "portfolio" then row[:portfolio]
        end
      end

      def due_group(due, today)
        return "no_date" unless due
        return "overdue" if due < today
        return "this_week" if due <= today + 7
        return "next_week" if due <= today + 14

        "later"
      end

      # The values in the order a board shows them: a known order first, the rest by name, the unset last.
      def order(values, field, statuses: [])
        known = case field.to_s
                when "status" then statuses
                when "pstatus" then AgilePages.project_statuses.map { |s| ProjectRows::STATUS[s] }
                when "priority" then PRIORITY
                when "due" then DUE.map { |d| I18n.t("planniq.agile.saved.due.#{d}") }
                else []
                end
        # Not set, and work outside every release train, come last.
        last = [I18n.t("planniq.agile.saved.no_train"), I18n.t("planniq.agile.saved.later_pi"), I18n.t("planniq.agile.saved.no_pi"), I18n.t("planniq.agile.not_set")]
        # Natural order, so Sprint 2 comes before Sprint 19.
        natural = ->(v) { v.to_s.split(/(\d+)/).map { |part| part.match?(/\A\d+\z/) ? [1, part.to_i] : [0, part.downcase] } }
        (known & values) + (values - known - last).sort_by(&natural) + (last & values)
      end
    end
  end
end
