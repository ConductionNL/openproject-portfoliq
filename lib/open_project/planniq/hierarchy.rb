# frozen_string_literal: true

module OpenProject
  module Planniq
    # Which kind of workspace may sit under which (ADR 0017, change portfolio-levels-and-hierarchy). A kind is
    # OpenProject's workspace type for a portfolio or program, and planniq's level for everything else. OpenProject
    # itself already refuses a portfolio under anything and a program under anything but a portfolio; these rules add
    # the levels. Plain Ruby, tested without Rails.
    module Hierarchy
      # A team is a Scrum team, whatever way it works in (Scrum, Kanban or PM²-Agile); there is no Kanban team level
      # (12 November 2026, ADR 0039).
      LEVELS = %i[solution_train release_train scrum_team project subproject simple_project].freeze
      LABELS = {
        solution_train: "Solution train", release_train: "Release train", scrum_team: "Scrum team",
        project: "Project", subproject: "Subproject", simple_project: "Simple project",
        portfolio: "Portfolio", program: "Program"
      }.freeze

      # Allowed parents per kind. nil stands for the top of the tree.
      PARENTS = {
        solution_train: %i[portfolio program],
        release_train: %i[portfolio program solution_train],
        scrum_team: [nil, :release_train],
        project: [nil, :portfolio, :program, :project],
        subproject: %i[project subproject],
        # A simple project only holds work items, like a task list (10 November 2026): on its own or in a portfolio,
        # program or project.
        simple_project: [nil, :portfolio, :program, :project]
      }.freeze

      # nil when the kind may sit under the parent kind, else the key of the message (config/locales/en.yml,
      # planniq.hierarchy.<key>). A workspace without a kind, made before planniq or by another plugin, is left alone.
      def self.error(kind:, parent:)
        allowed = PARENTS[kind&.to_sym]
        return if allowed.nil? || allowed.include?(parent&.to_sym)

        :"#{kind}_parent"
      end

      def self.label(kind)
        LABELS[kind&.to_sym]
      end
    end
  end
end
