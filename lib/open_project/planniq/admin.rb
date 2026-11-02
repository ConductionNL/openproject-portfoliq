# frozen_string_literal: true

module OpenProject
  module Planniq
    # Administration (change administration, ADRs 0035, 0036; OpAdminRoles, OpAdminTypes): the standard roles of
    # waterfall, agile and hybrid portfolios, programs and projects with what each may do, the name a copied role gets,
    # and the nineteen work item types in five groups. Plain Ruby, tested without Rails; AdminPages seeds and loads.
    module Admin
      # What a role may do, in the twin's words, and the OpenProject permissions behind each; planniq's own checks
      # (PI planning, deciding gates) have none.
      PERMISSIONS = {
        "project" => { "view_project" => %i[view_project], "edit_attributes" => %i[edit_project_attributes edit_project],
                       "manage_members" => %i[manage_members], "settings" => %i[select_project_modules edit_project], "subprojects" => %i[add_subprojects] },
        "work" => { "view_work" => %i[view_work_packages], "add_work" => %i[add_work_packages add_work_package_notes],
                    "edit_work" => %i[edit_work_packages], "edit_own" => %i[edit_own_work_package_notes], "delete_work" => %i[delete_work_packages] },
        "agile" => { "view_boards" => %i[show_board_views view_sprints], "plan_sprints" => %i[manage_sprint_items], "plan_pi" => [],
                     "manage_boards" => %i[manage_board_views] },
        "logs" => { "view_logs" => %i[view_work_packages], "edit_logs" => %i[add_work_packages edit_work_packages], "decide" => [] },
        "money" => { "log_hours" => %i[log_own_time], "view_hours" => %i[view_time_entries], "approve_hours" => %i[edit_time_entries],
                     "view_budgets" => %i[view_budgets], "edit_budgets" => %i[edit_budgets], "view_rates" => %i[view_hourly_rates view_cost_rates] },
        "collaborate" => { "read_wiki" => %i[view_wiki_pages view_meetings view_news], "edit_wiki" => %i[edit_wiki_pages],
                           "meetings" => %i[create_meetings edit_meetings] },
        "code" => { "view_code" => %i[view_changesets browse_repository], "manage_releases" => %i[manage_versions] },
        "portfolio" => { "see_portfolio" => %i[view_project], "score" => [], "goals" => [] }
      }.freeze
      ALL = PERMISSIONS.values.flat_map(&:keys).freeze

      READ = %w[view_project view_work view_boards view_logs read_wiki view_code see_portfolio].freeze
      MEMBER = (READ + %w[add_work edit_own log_hours]).freeze
      TEAM = (MEMBER + %w[edit_work view_hours meetings edit_wiki]).freeze
      LEAD = (TEAM + %w[edit_attributes manage_members plan_sprints manage_boards edit_logs view_budgets manage_releases]).freeze
      MANAGER = (LEAD + %w[settings subprojects delete_work decide approve_hours edit_budgets view_rates]).freeze

      # Group => [[role, ways of working, what it may do]].
      ROLES = {
        "portfolio" => [["Portfolio owner", "all", READ + %w[edit_attributes decide view_budgets edit_budgets score goals]],
                        ["Portfolio manager (PMO)", "all", LEAD + %w[decide edit_budgets score goals subprojects]],
                        ["Business owner", "agile", READ + %w[add_work decide score goals view_budgets]],
                        ["Epic owner", "agile", TEAM + %w[edit_logs score]]],
        "program" => [["Program manager", "all", MANAGER + %w[score]],
                      ["Solution train engineer", "agile", LEAD + %w[plan_pi decide]],
                      ["Release train engineer", "agile", LEAD + %w[plan_pi decide]],
                      ["Product or solution manager", "agile", TEAM + %w[plan_pi edit_logs score]],
                      ["System or solution architect", "agile", TEAM + %w[plan_pi edit_logs]]],
        "project" => [["Project manager", "waterfall", MANAGER],
                      ["Hybrid project manager", "hybrid", MANAGER + %w[plan_sprints plan_pi]],
                      ["Steering committee or board member", "waterfall", READ + %w[decide view_budgets]],
                      ["Project assurance", "waterfall", READ + %w[view_hours view_budgets edit_logs]],
                      ["Business manager", "hybrid", READ + %w[decide view_budgets score]],
                      ["Team manager", "waterfall", TEAM + %w[manage_members edit_logs]],
                      ["Project team member", "all", TEAM]],
        "team" => [["Product owner", "agile", TEAM + %w[plan_sprints manage_boards edit_logs manage_releases]],
                   ["Scrum master or team coach", "agile", TEAM + %w[plan_sprints manage_boards manage_members]],
                   ["Developer", "agile", TEAM]],
        "other" => [["Administrator", "all", ALL], ["Finance controller", "all", READ + %w[view_hours approve_hours view_budgets edit_budgets view_rates]],
                    ["Customer", "all", READ + %w[add_work edit_own]], ["Supplier or light user", "all", MEMBER], ["Reader", "all", READ]]
      }.freeze

      # Group => [[type, ID format, example, what it is, under, holds, workflow]].
      TYPES = {
        "strategy" => [["Goal", "G-n", "G-1 Digital sovereignty", "A strategic goal of the portfolio", "Portfolio", "Key results", %w[Draft Active Achieved Dropped]],
                       ["Key result", "KR-n.n", "KR-4.1 Find a document in 30 s", "A measurable result that shows a goal is met", "Goal", "Epics and projects", ["On track", "At risk", "Off track", "Met"]],
                       ["Request", "REQ-n", "REQ-9 Book appointments online", "An idea or demand that enters through intake", "Portfolio", "An epic or a project", ["New", "Scoring", "Ready for decision", "Approved", "Rejected"]]],
        "agile" => [["Epic", "E-n", "E-19 One sign-on and project folders", "A large initiative with a lean business case", "Goal or key result", "Capabilities and features", ["Funnel", "Reviewing", "Analyzing", "Portfolio backlog", "Implementing", "Done"]],
                    ["Capability", "C-n", "C-4 One sign-on", "What several release trains deliver together", "Epic", "Features", %w[Funnel Analyzing Backlog Implementing Done]],
                    ["Feature", "F-n", "F-61 Phase 3 sites", "A service a release train delivers within one PI", "Capability or epic", "User stories", ["New", "In development", "In review", "Done"]],
                    ["User story", "#n", "#58521 Share the folder with the project members", "A small piece of value, done within a sprint", "Feature", "Tasks", ["New", "Ready", "In development", "In review", "Done"]],
                    ["Impediment", "#n", "Lyon test realm not reachable", "What blocks a team, owned by the Scrum master", "Scrum team", "Tasks to remove it", %w[Open Solved]],
                    ["Retrospective action", "#n", "#58661 Split stories above 8 points", "An improvement the team agreed", "Sprint retrospective", "Nothing", ["New", "In progress", "Done"]]],
        "every" => [["Task", "#n", "#58440 Send OIDC client settings to Lyon", "A piece of work for one person", "Any work item", "Subtasks", ["New", "In development", "In review", "Done"]],
                    ["Bug", "#n", "#58231 Gantt PDF export drops trailing columns", "Something that does not work as it should", "Feature, story or project", "Tasks", ["New", "Confirmed", "In development", "In review", "Closed"]],
                    ["Milestone", "#n", "Go-live Lyon phase 2, 2 November", "A point in time on the roadmap", "Project or epic", "Nothing", %w[Planned Reached Missed]],
                    ["Service request", "SD-n", "SD-214 Cannot open project folder after rename", "A question or incident through the service desk", "Service desk queue", "A bug or task", ["New", "In progress", "Waiting", "Solved"]]],
        "classic" => [["Work package", "WPn.n", "WP2.3 Migrate the archive", "A planned piece of work of a phase", "Deliverable or phase", "Tasks", ["New", "In progress", "Done"]],
                      ["Deliverable", "#n", "Records archive, migrated", "A product a project hands over", "Project or phase", "Work packages", ["Planned", "In progress", "Accepted"]]],
        "logs" => [["Risk", "R-n", "R-3 Permits take longer", "What may happen, with probability and impact", "Any work item", "Measures", %w[Open Mitigated Closed]],
                   ["Issue", "I-n", "I-2 Two departments on the old mail server", "What is going wrong now", "Any work item", "Actions", %w[Open Solved]],
                   ["Decision", "D-n", "D-5 Phase 2 goes live on 2 November", "A decision with its chain of approvers", "Any work item", "Nothing", %w[Waiting Approved Rejected]],
                   ["Change request", "CR-n", "CR-4 Add the archive department", "A change to scope, time or money", "Any work item", "Nothing", %w[Waiting Approved Rejected]]]
      }.freeze

      class << self
        def standard_names = ROLES.values.flatten(1).map(&:first)

        def standard?(name) = standard_names.include?(name.to_s)

        def group_of(name) = ROLES.find { |_, roles| roles.any? { |r| r.first == name.to_s } }&.first

        # The OpenProject permissions of a list of planniq permissions, kept to those that exist.
        def op_permissions(keys, existing)
          wanted = PERMISSIONS.values.inject(:merge).values_at(*keys).compact.flatten.uniq
          wanted & existing.map(&:to_sym)
        end

        # The name of a copy: "Release train engineer (custom)", then "(custom 2)" and so on.
        def copy_name(name, taken)
          base = "#{name} (custom)"
          return base unless taken.include?(base)

          (2..).each { |i| return "#{name} (custom #{i})" unless taken.include?("#{name} (custom #{i})") }
        end

        # Roles grouped for a dropdown: [[group, [names]]], standard groups in order, then custom roles.
        def grouped(names)
          groups = ROLES.map { |g, roles| [g, roles.map(&:first) & names] }.reject { |_, n| n.empty? }
          custom = names - standard_names
          custom.empty? ? groups : groups + [["custom", custom]]
        end

        def type_count = TYPES.values.sum(&:length)
      end
    end
  end
end
