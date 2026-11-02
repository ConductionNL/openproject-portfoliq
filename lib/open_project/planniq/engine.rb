# frozen_string_literal: true

require "open_project/plugins"

module OpenProject
  module Planniq
    class Engine < ::Rails::Engine
      engine_name :openproject_planniq

      include OpenProject::Plugins::ActsAsOpEngine

      # Menus, permissions and project modules are added here as their OpenSpec changes are built.
      register "openproject-planniq",
               author_url: "https://github.com/Giplat/planniq",
               bundled: false,
               settings: { default: {} } do
        # The global Timelines page (change timelines).
        menu :global_menu, :planniq_timelines, { controller: "/planniq/timelines", action: :index },
             caption: :"planniq.timelines.title", after: :projects, icon: "op-view-timeline"
        # Planniq's Portfolios page (change portfolios).
        menu :global_menu, :planniq_portfolios, { controller: "/planniq/portfolios", action: :index },
             caption: :"planniq.portfolios.title", after: :projects, icon: "briefcase"
      end

      # Change portfolio-levels-and-hierarchy: the project attributes, the hierarchy rules and New project. Rails
      # callbacks and an included validation on OpenProject's own classes; no core file is changed (ADR 0018).
      config.to_prepare do
        require "open_project/planniq/attributes"
        require "open_project/planniq/project_rules"
        require "open_project/planniq/new_project_flow"
        require "open_project/planniq/project_rows"
        require "open_project/planniq/projects_page"
        require "open_project/planniq/demo"
        require "open_project/planniq/work_item_rows"
        require "open_project/planniq/work_items_page"
        require "open_project/planniq/life_cycle"
        require "open_project/planniq/project_overview"
        require "open_project/planniq/agile"
        require "open_project/planniq/agile_pages"
        require "open_project/planniq/home"
        require "open_project/planniq/home_page"
        require "open_project/planniq/timeline"
        require "open_project/planniq/timelines_page"
        require "open_project/planniq/portfolios_page"

        project = ::Project
        project.include(OpenProject::Planniq::NewProjectFlow::ProjectDefaults) unless project.include?(OpenProject::Planniq::NewProjectFlow::ProjectDefaults)
        project.include(OpenProject::Planniq::ProjectRules) unless project.include?(OpenProject::Planniq::ProjectRules)
        OpenProject::Planniq::NewProjectFlow.install!
        OpenProject::Planniq::ProjectsPage.install!
        OpenProject::Planniq::WorkItemsPage.install!
        OpenProject::Planniq::ProjectOverview.install!
        OpenProject::Planniq::AgilePages.install!
        OpenProject::Planniq::HomePage.install!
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
