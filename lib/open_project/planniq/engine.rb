# frozen_string_literal: true

require "open_project/plugins"

module OpenProject
  module Planniq
    class Engine < ::Rails::Engine
      engine_name :openproject_planniq

      include OpenProject::Plugins::ActsAsOpEngine

      # The daily round of Workflows.
      add_cron_jobs { { "Planniq::WorkflowTickJob": { cron: "0 8 * * *", class: "Planniq::WorkflowTickJob" } } }
      # Clears simulations nobody touched for a month.
      add_cron_jobs { { "Planniq::SimulationSweepJob": { cron: "0 3 * * *", class: "Planniq::SimulationSweepJob" } } }
      # The scheduled reports of Finances.
      add_cron_jobs { { "Planniq::ReportRoundJob": { cron: "0 6 * * *", class: "Planniq::ReportRoundJob" } } }

      # Menus, permissions and project modules are added here as their OpenSpec changes are built.
      register "openproject-planniq",
               bundled: false,
               settings: { default: {} } do
        # The global Timelines page (change timelines).
        menu :global_menu, :planniq_timelines, { controller: "/planniq/timelines", action: :index },
             caption: :"planniq.timelines.title", after: :projects, icon: "op-view-timeline"
        # Simulations, on a simulation server only (ADR 0041).
        menu :global_menu, :planniq_simulations, { controller: "/planniq/simulations", action: :index },
             caption: :"planniq.simulations.title", after: :projects, icon: "play",
             if: ->(_) { ENV["SIMULATION_SERVER"] == "1" }
        # Planniq's Portfolios page (change portfolios).
        menu :global_menu, :planniq_portfolios, { controller: "/planniq/portfolios", action: :index },
             caption: :"planniq.portfolios.title", after: :projects, icon: "briefcase"
        # Decisions and a project's logs (change decisions-intake).
        menu :global_menu, :planniq_decisions, { controller: "/planniq/decisions", action: :index },
             caption: :"planniq.decisions.title", after: :projects, icon: "check-circle"
        # These project items check a real permission themselves: core's menu check refuses a public permission to
        # anyone but an administrator, so the items would stay hidden from every member.
        menu :project_menu, :planniq_roadmaps, { controller: "/planniq/roadmaps", action: :show }, param: :project_id,
             caption: :"planniq.roadmaps.title", after: :work_packages, icon: "op-view-timeline", skip_permissions_check: true,
             if: ->(project) { project.module_enabled?(:work_package_tracking) && User.current.allowed_in_project?(:view_work_packages, project) && !OpenProject::Planniq::Attributes.simple?(project) }
        # Agile keeps no logs: trains and Scrum teams look back in sprint reviews and retrospectives (OpNav).
        menu :project_menu, :planniq_logs, { controller: "/planniq/decisions", action: :logs }, param: :project_id,
             caption: :"planniq.logs.logs", after: :work_packages, icon: "alert", skip_permissions_check: true,
             if: ->(project) {
               project.module_enabled?(:work_package_tracking) && User.current.allowed_in_project?(:view_work_packages, project) &&
                 !%w[solution_train release_train scrum_team simple_project].include?(OpenProject::Planniq::Attributes.kind_of(project).to_s)
             }
        # Standard roles and the work item types in Administration (change administration).
        menu :admin_menu, :planniq_admin_roles, { controller: "/planniq/admin", action: :roles },
             caption: :"planniq.admin.roles.title", after: :roles, icon: "people"
        menu :admin_menu, :planniq_admin_types, { controller: "/planniq/admin", action: :types },
             caption: :"planniq.admin.types.title", after: :types, icon: "check-circle"
        # People in your projects (change people-and-account).
        menu :global_menu, :planniq_people, { controller: "/planniq/people", action: :index },
             caption: :"planniq.people.title", after: :projects, icon: "people"
        # Delivery across projects and in a project (change delivery).
        menu :global_menu, :planniq_delivery, { controller: "/planniq/delivery", action: :index },
             caption: :"planniq.delivery.title", after: :projects, icon: "rocket"
        menu :project_menu, :planniq_project_delivery, { controller: "/planniq/delivery", action: :show }, param: :project_id,
             caption: :"planniq.delivery.title", after: :work_packages, icon: "git-branch", skip_permissions_check: true,
             if: ->(project) { project.module_enabled?(:work_package_tracking) && User.current.allowed_in_project?(:view_work_packages, project) &&
                               !%i[program solution_train simple_project].include?(OpenProject::Planniq::Attributes.kind_of(project)&.to_sym) }
        # The service desk and its request portal (change service-desk).
        menu :global_menu, :planniq_service_desk, { controller: "/planniq/service_desk", action: :index },
             caption: :"planniq.desk.title", after: :projects, icon: "inbox"
        # Workflows, for administrators and workflow builders (change workflows).
        menu :global_menu, :planniq_workflows, { controller: "/planniq/workflows", action: :index },
             caption: :"planniq.workflows.title", after: :projects, icon: "workflow",
             if: ->(*) { OpenProject::Planniq::WorkflowsPage.builder?(User.current) }
        # Reports (change reports).
        menu :global_menu, :planniq_reports, { controller: "/planniq/reports", action: :index },
             caption: :"planniq.reports.title", after: :projects, icon: "graph"
        # The global Wiki page (change meetings-wiki-news).
        menu :global_menu, :planniq_wiki, { controller: "/planniq/collaborate", action: :wiki },
             caption: :"planniq.wiki.title", after: :news, icon: "book"
        # Hours across projects (change resources).
        menu :global_menu, :planniq_resources, { controller: "/planniq/resources", action: :index },
             caption: :"planniq.resources.title", after: :projects, icon: "people"
        # Finances across projects, and a project's hours and budget (change money-and-time).
        menu :global_menu, :planniq_finances, { controller: "/planniq/money", action: :finances },
             caption: :"planniq.money.finances", after: :projects, icon: "op-cost-reports"
        menu :project_menu, :planniq_money, { controller: "/planniq/money", action: :show }, param: :project_id,
             caption: :"planniq.money.title", after: :work_packages, icon: "op-cost-reports", skip_permissions_check: true,
             if: ->(project) {
               (project.module_enabled?(:costs) || project.module_enabled?(:time_tracking) || project.module_enabled?(:budgets)) &&
                 %i[view_time_entries view_own_time_entries log_own_time view_budgets].any? { |p| User.current.allowed_in_project?(p, project) }
             }
        # The Goals page (change goals).
        menu :global_menu, :planniq_goals, { controller: "/planniq/goals", action: :index },
             caption: :"planniq.goals.title", after: :projects, icon: "goal"
        # The same pages in the list under the nine-dot button, which reads the top menu, not the global one.
        {
          planniq_timelines: ["/planniq/timelines", :index, :"planniq.timelines.title"],
          planniq_portfolios: ["/planniq/portfolios", :index, :"planniq.portfolios.title"],
          planniq_decisions: ["/planniq/decisions", :index, :"planniq.decisions.title"],
          planniq_people: ["/planniq/people", :index, :"planniq.people.title"],
          planniq_delivery: ["/planniq/delivery", :index, :"planniq.delivery.title"],
          planniq_service_desk: ["/planniq/service_desk", :index, :"planniq.desk.title"],
          planniq_workflows: ["/planniq/workflows", :index, :"planniq.workflows.title"],
          planniq_reports: ["/planniq/reports", :index, :"planniq.reports.title"],
          planniq_wiki: ["/planniq/collaborate", :wiki, :"planniq.wiki.title"],
          planniq_resources: ["/planniq/resources", :index, :"planniq.resources.title"],
          planniq_finances: ["/planniq/money", :finances, :"planniq.money.finances"],
          planniq_goals: ["/planniq/goals", :index, :"planniq.goals.title"]
        }.each do |name, (controller, action, caption)|
          menu :top_menu, name, { controller:, action: }, context: :modules, caption:, after: :projects,
                                                          skip_permissions_check: true,
                                                          if: name == :planniq_workflows ? ->(*) { OpenProject::Planniq::WorkflowsPage.builder?(User.current) } : ->(*) { User.current.logged? }
        end
        # A train's PI planner (change trains-and-pi); its permission is mapped in to_prepare.
        menu :project_menu, :planniq_pi, { controller: "/planniq/pi", action: :index }, param: :project_id,
             caption: :"planniq.pi.planner", after: :overview, icon: "op-view-timeline", skip_permissions_check: true,
             if: ->(project) { (OpenProject::Planniq::PiPages.train?(project) || OpenProject::Planniq::PiPages.portfolio?(project)) &&
                               User.current.allowed_in_project?(:view_work_packages, project) }
      end

      # Change portfolio-levels-and-hierarchy: the project attributes, the hierarchy rules and New project. Rails
      # callbacks and an included validation on OpenProject's own classes; no core file is changed (ADR 0018).
      # A board you built and starred shows under the star in the top bar (10 November 2026, ADR 0039).
      config.to_prepare do
        if defined?(::OpenProject::Thematiq::Shell::Favourites) && !::OpenProject::Thematiq::Shell::Favourites.sources.any? { |s| s.respond_to?(:planniq_boards) }
          source = lambda do |user|
            ::Planniq::SavedBoard.where(user_id: user.id, favourite: true).order(:name).map do |sb|
              { label: sb.name, href: Rails.application.routes.url_helpers.work_package_boards_path(tab: sb.tab), kind: I18n.t("planniq.agile.saved.star_kind") }
            end
          end
          source.define_singleton_method(:planniq_boards) { true }
          ::OpenProject::Thematiq::Shell::Favourites.register(&source)
        end
      end

      config.to_prepare do
        require "open_project/planniq/moment_dates"
        require "open_project/planniq/agifall"
        require "open_project/planniq/agifall_pages"
        require "open_project/planniq/earned_value"
        require "open_project/planniq/billing"
        require "open_project/planniq/finance_dashboard"
        require "open_project/planniq/finance_dashboard_page"
        require "open_project/planniq/finance_reports"
        require "open_project/planniq/waterfall_pages"
        require "open_project/planniq/project_items"
        ::API::V3::Configuration::ConfigurationRepresenter.prepend(OpenProject::Planniq::MomentDates)
        require "open_project/planniq/attributes"
        require "open_project/planniq/project_rules"
        require "open_project/planniq/new_project_flow"
        require "open_project/planniq/project_rows"
        require "open_project/planniq/classic_work"
        require "open_project/planniq/board_fields"
        require "open_project/planniq/projects_page"
        require "open_project/planniq/project_tabs"
        require "open_project/planniq/demo"
        require "open_project/planniq/ministry_seed"
        require "open_project/planniq/work_item_rows"
        require "open_project/planniq/work_items_page"
        require "open_project/planniq/project_items_page"
        require "open_project/planniq/life_cycle"
        require "open_project/planniq/project_overview"
        require "open_project/planniq/agile"
        require "open_project/planniq/dependencies"
        require "open_project/planniq/program_board"
        require "open_project/planniq/team_reports"
        require "open_project/planniq/train_tabs"
        require "open_project/planniq/roadmap"
        require "open_project/planniq/roadmap_page"
        require "open_project/planniq/pi_roadmap"
        require "open_project/planniq/preferences"
        require "open_project/planniq/account_page"
        require "open_project/planniq/members_page"
        require "open_project/planniq/activity_page"
        require "open_project/planniq/admin_overview"
        require "open_project/planniq/agile_pages"
        require "open_project/planniq/home"
        require "open_project/planniq/home_page"
        require "open_project/planniq/widget_charts"
        require "open_project/planniq/widget_boards"
        require "open_project/planniq/delivery_widgets"
        require "open_project/planniq/home_widgets"
        require "open_project/planniq/home_icons"
        require "open_project/planniq/timeline"
        require "open_project/planniq/timelines_page"
        require "open_project/planniq/portfolios_page"
        require "open_project/planniq/pi"
        require "open_project/planniq/pi_pages"
        require "open_project/planniq/value_streams"
        require "open_project/planniq/goals"
        require "open_project/planniq/goals_page"
        require "open_project/planniq/money"
        require "open_project/planniq/money_pages"
        require "open_project/planniq/resources"
        require "open_project/planniq/resources_page"
        require "open_project/planniq/my_hours"
        require "open_project/planniq/reports_overview"
        require "open_project/planniq/project_health"
        require "open_project/planniq/project_widgets"
        require "open_project/planniq/collaborate"
        require "open_project/planniq/collaborate_pages"
        require "open_project/planniq/reports"
        require "open_project/planniq/reports_page"
        require "open_project/planniq/decide"
        require "open_project/planniq/decide_pages"
        require "open_project/planniq/flow"
        require "open_project/planniq/workflows_page"
        require "open_project/planniq/notifications_page"
        require "open_project/planniq/item_keys"
        require "open_project/planniq/packages"
        require "open_project/planniq/package_seed"
        require "open_project/planniq/desk"
        require "open_project/planniq/desk_page"
        require "open_project/planniq/delivery"
        require "open_project/planniq/delivery_pages"
        require "open_project/planniq/people"
        require "open_project/planniq/people_page"
        require "open_project/planniq/people_seed"
        require "open_project/planniq/admin"
        require "open_project/planniq/admin_pages"
        require "open_project/planniq/onboarding"
        require "open_project/planniq/onboarding_pages"
        require "open_project/planniq/widget_sizes"
        require "open_project/planniq/critical_path"
        require "open_project/planniq/simulation"
        require "open_project/planniq/demo_clock"
        require "open_project/planniq/simulation_runs"
        require "open_project/planniq/simulation_hooks"
        require "open_project/planniq/new_work_item_hooks"
        require "open_project/planniq/report_round"
        require "open_project/planniq/widget_size_hooks"

        project = ::Project
        project.include(OpenProject::Planniq::NewProjectFlow::ProjectDefaults) unless project.include?(OpenProject::Planniq::NewProjectFlow::ProjectDefaults)
        project.include(OpenProject::Planniq::ProjectRules) unless project.include?(OpenProject::Planniq::ProjectRules)
        OpenProject::Planniq::NewProjectFlow.install!
        OpenProject::Planniq::ProjectsPage.install!
        OpenProject::Planniq::WorkItemsPage.install!
        OpenProject::Planniq::ProjectItemsPage.install!
        OpenProject::Planniq::ProjectOverview.install!
        OpenProject::Planniq::AgilePages.install!
        OpenProject::Planniq::HomePage.install!
        OpenProject::Planniq::CollaboratePages.install!
        OpenProject::Planniq::MembersPage.install!
        OpenProject::Planniq::ActivityPage.install!
        OpenProject::Planniq::AccountPage.install!
        OpenProject::Planniq::AdminOverview.install!
        OpenProject::Planniq::WorkflowsPage.install!
        OpenProject::Planniq::NotificationsPage.install!
        OpenProject::Planniq::ItemKeys.install!
        OpenProject::Planniq::RoadmapPage.install!
        ::WorkPackage.include(OpenProject::Planniq::ItemKeys::Hooks) unless ::WorkPackage.include?(OpenProject::Planniq::ItemKeys::Hooks)
        OpenProject::Planniq::OnboardingPages.install!
        # Who sees everyone's simulations on a simulation server; the role Simulation trainer holds it.
        unless OpenProject::AccessControl.permission(:view_simulation_runs)
          OpenProject::AccessControl.map do |map|
            map.permission :view_simulation_runs, {}, permissible_on: :global, require: :loggedin
          end
        end
        # Who may build workflows without being an administrator; the role Workflow builder holds it.
        unless OpenProject::AccessControl.permission(:manage_planniq_workflows)
          OpenProject::AccessControl.map do |map|
            map.permission :manage_planniq_workflows, { "planniq/workflows": %i[index create update destroy add_step update_step remove_step runs] },
                           permissible_on: :global, require: :loggedin
          end
        end
        # Every member of a train sees its PI planner; the controller checks who may vote, ask for a sprint change or
        # decide on one.
        unless OpenProject::AccessControl.permission(:view_pi_planning)
          OpenProject::AccessControl.map do |map|
            map.permission :view_pi_planning, { "planniq/pi": %i[index vote create_change approve decline] }, permissible_on: :project, public: true
          end
        end
        # A project's logs (change decisions-intake); the controller checks who may see work items.
        unless OpenProject::AccessControl.permission(:view_planniq_logs)
          OpenProject::AccessControl.map do |map|
            map.permission :view_planniq_logs, { "planniq/decisions": %i[logs] }, permissible_on: :project, public: true
          end
        end
        # A project's Delivery (change delivery); the controller checks who may see work items.
        unless OpenProject::AccessControl.permission(:view_planniq_delivery)
          OpenProject::AccessControl.map do |map|
            map.permission :view_planniq_delivery, { "planniq/delivery": %i[show link_repo add_case start_run record run_pipeline create_plan destroy_plan] }, permissible_on: :project, public: true
          end
        end
        # A project's hours and budget, and a portfolio's lean budget (change money-and-time); the controller checks
        # who may see costs.
        unless OpenProject::AccessControl.permission(:view_planniq_money)
          OpenProject::AccessControl.map do |map|
            map.permission :view_planniq_money, { "planniq/money": %i[show lean update_lean log submit_week decide_week] }, permissible_on: :project, public: true
          end
        end
      end

      # OpNav has no second level under Backlogs and Boards, and Sprints beside Backlogs on a Scrum team. Run after core's
      # items are mapped; the item keeps core's name, so its page still marks it current.
      # My page is the tab My role of People (10 November 2026, ADR 0039): the account menu names it so. Core's caption is
      # a string read at boot, so the item goes back in with planniq's label.
      config.after_initialize do
        Redmine::MenuManager.map(:account_menu) do |menu|
          next unless menu.find(:my_page)

          menu.delete(:my_page)
          menu.push(:my_page, :my_page_path, caption: :"planniq.people.tabs.role", icon: :person, before: :my_profile,
                                             if: ->(_) { User.current.logged? })
        end
      end

      config.after_initialize do
        Redmine::MenuManager.map(:project_menu) do |menu, _project|
          # The mapper's delete only knows the root: a second level goes through its own parent.
          { backlogs: %i[backlog all_sprints], boards: %i[board_menu] }.each do |parent, children|
            children.each { |name| (item = menu.find(name)) && menu.find(parent)&.remove!(item) }
          end
          menu.push(:all_sprints, { controller: "/backlogs/sprints", action: :index }, param: :project_id, after: :backlogs,
                                  caption: :"planniq.agile.sprints_menu", icon: "op-backlogs",
                                  if: ->(project) { project.module_enabled?(:backlogs) && OpenProject::Planniq::Attributes.kind_of(project).to_s == "scrum_team" })
          # Retrospectives under Track, after Meetings, for a Scrum team (16 November 2026, design-system ADR 0039): the
          # Retrospectives tab of its Sprints page, the next retrospective and what each one agreed.
          menu.push(:planniq_retros, { controller: "/backlogs/sprints", action: :index, tab: "retros" }, param: :project_id, after: :meetings,
                                     caption: :"planniq.agile.retros_menu", icon: "comment-discussion",
                                     if: ->(project) { project.module_enabled?(:backlogs) && OpenProject::Planniq::Attributes.kind_of(project).to_s == "scrum_team" })
          # Iterations under Work, after Backlogs, for a release train (16 November 2026, design-system ADR 0039): the
          # train's Team cadence, its iterations against the sprints of its teams.
          menu.push(:planniq_iterations, { controller: "/planniq/pi", action: :index, tab: "cadence" }, param: :project_id, after: :backlogs,
                                         caption: :"planniq.pi.iterations_menu", icon: "op-backlogs", skip_permissions_check: true,
                                         if: ->(project) { OpenProject::Planniq::Attributes.kind_of(project).to_s == "release_train" &&
                                                           User.current.allowed_in_project?(:view_work_packages, project) })
        end
      end

      config.after_initialize do
        next if OpenProject::Planniq::Compatible.tested?

        Rails.logger.warn(
          "[openproject-planniq] OpenProject #{OpenProject::Planniq::Compatible.running} is not a tested release. " \
          "Tested: #{OpenProject::Planniq::Compatible::TESTED.join(', ')}."
        )
      end
    end
  end
end
