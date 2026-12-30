# frozen_string_literal: true

module OpenProject
  module Planniq
    # What New project offers, as the twin's OpCreateProject draws it (change portfolio-levels-and-hierarchy): first the
    # choice of what to create, then the ways of working that fit it, each with the modules it switches on. Plain data
    # without Rails, so it is tested under plain Ruby.
    module WaysOfWorking
      # The icon is the path data of the outline icon in OpCreateProject (24 px grid).
      Choice = Struct.new(:key, :label, :help, :icon, keyword_init: true)
      Way = Struct.new(:key, :family, :label, :help, :choices, :summary, :modules, keyword_init: true)

      CHOICES = [
        Choice.new(key: :portfolio, icon: "M3 3h7v9H3zM14 3h7v5h-7zM14 12h7v9h-7zM3 16h7v5H3z",
                   label: "Portfolio",
                   help: "Groups work with portfolio fields: a portfolio, a program or a solution train, with goals and a budget."),
        Choice.new(key: :project, icon: "M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01",
                   label: "Project",
                   help: "Temporary work with a goal, a budget and an end, in a portfolio or program."),
        Choice.new(key: :team, icon: "M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8M22 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75",
                   label: "Scrum team",
                   help: "A long-lived, multidisciplinary team in a release train, with people from any team. No finish date, no budget."),
        Choice.new(key: :subproject, icon: "M6 3v12M6 15a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM18 9a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM18 9a9 9 0 0 1-9 9",
                   label: "Subproject",
                   help: "A project under a parent, such as a release train under a portfolio or a part of a project."),
        # A simple project (10 November 2026): only work items, like a task list.
        Choice.new(key: :simple, icon: "M9 6h11M9 12h11M9 18h11M3 6l1.5 1.5L7 5M3 12l1.5 1.5L7 11M3 18l1.5 1.5L7 17",
                   label: "Simple project",
                   help: "Only work items, like a task list: no phases, budget, board or sprints. On its own or in a portfolio.")
      ].freeze

      # The modules are OpenProject's module names; the summary is the list the twin shows.
      WAYS = [
        Way.new(key: :safe, family: "Scaled agile", label: "SAFe", choices: %i[portfolio],
                help: "Release trains and program increments, a lean budget with guardrails per value stream label.",
                summary: ["Strategic goals", "Portfolio backlog", "Portfolio board", "PI planner", "Roadmaps by PI", "Lean budget"],
                modules: %w[work_package_tracking board_view gantt budgets wiki news]),
        Way.new(key: :classic, family: "Classic", label: "Project portfolio or program", choices: %i[portfolio],
                help: "Projects grouped by portfolio or program, with status, budget and milestones.",
                summary: ["Strategic goals", "Project list", "Roadmaps", "Budgets", "Status reports"],
                modules: %w[work_package_tracking gantt budgets wiki news]),
        # Mixed (13 November 2026, design-system ADR 0039): release trains and teams next to projects with phases and
        # gates, in one portfolio, as Digital Sovereignty runs.
        Way.new(key: :mixed, family: "Hybrid", label: "Mixed", choices: %i[portfolio],
                help: "Release trains and teams next to projects with phases and gates, in one portfolio.",
                summary: ["Strategic goals", "Portfolio backlog", "Project list", "Roadmaps", "Budgets", "Lean budget"],
                modules: %w[work_package_tracking board_view gantt budgets wiki news]),
        Way.new(key: :waterfall, family: "Classic", label: "Waterfall", choices: %i[project subproject],
                help: "Stages one after another, with a board, tolerances and a fixed budget.",
                summary: ["Roadmaps (Gantt)", "Stages and gates", "Project board", "Budgets with SPI and CPI", "Risk and issue register", "Meetings"],
                modules: %w[work_package_tracking gantt budgets costs meetings wiki]),
        # PRINCE2, PMBOK and PMflex as ways of their own (ADR 0041), described in our own words.
        Way.new(key: :prince2, family: "Classic", label: "PRINCE2", choices: %i[project subproject],
                help: "Managed by stages: a project board authorises each stage, the project manager works within tolerances and raises an exception when they will be passed.",
                summary: ["Stages and gates", "Project board", "Tolerances and exceptions", "Business case", "Risk, issue and quality registers", "Lessons log"],
                modules: %w[work_package_tracking gantt budgets costs meetings wiki documents]),
        Way.new(key: :pmbok, family: "Classic", label: "PMBOK (predictive)", choices: %i[project subproject],
                help: "Plan-driven, as the PMI describes it: baselines for scope, schedule and cost, a critical path, and earned value to see where the project stands.",
                summary: ["Baselines (Gantt)", "Critical path", "Earned value", "Stakeholder and risk registers", "Change control", "Budgets"],
                modules: %w[work_package_tracking gantt budgets costs meetings wiki documents]),
        Way.new(key: :pm2, family: "Classic", label: "PM²", choices: %i[project subproject],
                help: "The EU method: Initiating, Planning, Executing and Closing, with gates and a steering committee.",
                summary: ["Phases and gates", "Steering committee", "Project charter and handbook", "Work plan (Gantt)", "Risk, issue and decision logs", "Budgets"],
                modules: %w[work_package_tracking gantt budgets costs meetings wiki documents]),
        Way.new(key: :pmflex, family: "Classic", label: "PMflex", choices: %i[project subproject],
                help: "The German federal standard, built on PM²: phases and gates, with as much method as the size of the project needs.",
                summary: ["Phases and gates", "Tailored to the project's size", "Steering committee", "Project handbook", "Risk and decision logs", "Budgets"],
                modules: %w[work_package_tracking gantt budgets costs meetings wiki documents]),
        Way.new(key: :hybrid, family: "Hybrid", label: "Agifall", choices: %i[project subproject],
                help: "A plan with stages and milestones, delivered by an agile team in sprints.",
                summary: ["Roadmaps (Gantt)", "Milestones", "Delivered by a team", "Backlogs and sprints", "Budgets"],
                modules: %w[work_package_tracking gantt backlogs board_view budgets costs meetings]),
        Way.new(key: :pm2agile, family: "Hybrid", label: "PM²-Agile", choices: %i[project team],
                help: "PM² governance and phases, with an agile team that executes in iterations.",
                summary: ["Phases and gates", "Steering committee", "Delivered by a team", "Backlogs and sprints", "Budgets"],
                modules: %w[work_package_tracking gantt backlogs board_view budgets costs meetings documents]),
        Way.new(key: :scrum, family: "Agile", label: "Scrum", choices: %i[team],
                help: "Sprints of two weeks with a team backlog, a sprint goal and a burndown.",
                summary: ["Team backlog and sprints", "Sprint board", "Burndown", "Velocity and capacity", "Team planner", "Meetings"],
                modules: %w[work_package_tracking backlogs board_view team_planner_view meetings wiki]),
        Way.new(key: :kanban, family: "Agile", label: "Kanban", choices: %i[team],
                help: "A continuous flow on a board, with WIP limits and quick filters.",
                summary: ["Kanban board", "WIP limits", "Quick filters", "Flow metrics", "Meetings"],
                modules: %w[work_package_tracking board_view meetings wiki]),
        Way.new(key: :task_list, family: "Simple", label: "Task list", choices: %i[simple],
                help: "A list of work items with who does them and when they are due. Nothing else.",
                summary: ["Work items as a list", "Assignee and due date", "Status"],
                modules: %w[work_package_tracking]),
        Way.new(key: :art, family: "Scaled agile", label: "Agile release train", choices: %i[subproject],
                help: "A train of long-lived teams under a portfolio, labelled with its value stream, planning together each PI.",
                summary: ["ART backlog", "Release train board", "PI planner", "PI objectives", "Teams under it"],
                modules: %w[work_package_tracking backlogs board_view gantt meetings wiki])
      ].freeze

      # What a portfolio choice may be: OpenProject's own workspace types, or planniq's solution train.
      PORTFOLIO_LEVELS = %i[portfolio program solution_train].freeze

      def self.choice(key) = CHOICES.find { |choice| choice.key == key.to_sym }
      def self.way(key) = WAYS.find { |way| way.key == key.to_sym }

      # Whether a way of working, by its label, is agile (OpProjects colours those blue and the classic ones amber).
      AGILE = %i[safe art pm2agile scrum kanban].freeze
      def self.agile?(label) = AGILE.include?(WAYS.find { |way| way.label == label.to_s }&.key)

      # The classes that give a way of working its colour, the same on every page (Projects, Portfolios).
      def self.css_classes(label)
        slug = label.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
        ["planniq-way", agile?(label) ? "planniq-way--agile" : "planniq-way--classic", "planniq-way--#{slug}"]
      end

      # The ways whose project page is Stages and gates, with a board, tolerances and registers (OpProjectWaterfall).
      STAGED = %i[waterfall prince2 pmbok].freeze
      def self.staged?(key) = STAGED.include?(key.to_s.to_sym) && !key.to_s.empty?

      # A team works in Scrum, Kanban or PM²-Agile, in that order (12 November 2026).
      TEAM_ORDER = %i[scrum kanban pm2agile].freeze

      def self.for_choice(key)
        list = WAYS.select { |way| way.choices.include?(key.to_sym) }
        key.to_sym == :team ? list.sort_by { |way| TEAM_ORDER.index(way.key) || TEAM_ORDER.length } : list
      end

      # The way that is selected when the choice changes: the first that fits, as the twin does.
      def self.default_for(key)
        for_choice(key).first
      end

      # What the choice and the way make. Returns [workspace_type, level]: a portfolio or program is OpenProject's own
      # workspace type without a planniq level; everything else is a project with a level.
      def self.result(choice:, way:, portfolio_level: :portfolio)
        case [choice.to_sym, way.to_sym]
        in [:portfolio, _]
          level = portfolio_level.to_sym
          raise ArgumentError, "unknown portfolio level #{level}" unless PORTFOLIO_LEVELS.include?(level)

          level == :solution_train ? ["project", :solution_train] : [level.to_s, nil]
        in [:team, _] then ["project", :scrum_team]
        in [:subproject, :art] then ["project", :release_train]
        in [:subproject, _] then ["project", :subproject]
        in [:project, _] then ["project", :project]
        in [:simple, _] then ["project", :simple_project]
        end
      end
    end
  end
end
