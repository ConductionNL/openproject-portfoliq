# frozen_string_literal: true

module OpenProject
  module Planniq
    # Renders planniq's list for exactly /projects/:id/work_packages in the browser. A saved query, ?classic=1, the split
    # view and every other format stay OpenProject's; All filters on the page opens that list. No core file is changed.
    module ProjectItemsPage
      CORE_PARAMS = %w[query_id query_props columns sortBy filters classic].freeze

      def self.install!
        controller = ::WorkPackagesController
        return if controller.include?(ControllerCallbacks)

        controller.include(ControllerCallbacks)
        controller.helper(::Planniq::AgileHelper)
        controller.helper(::Planniq::ProjectsHelper)
      end

      def self.ours?(format:, path:, identifier:, params:)
        format.to_s == "html" && path.to_s.chomp("/") == "/projects/#{identifier}/work_packages" && CORE_PARAMS.none? { |key| params[key].present? }
      end

      def self.rows(project, user)
        ::WorkPackage.visible(user).where(project:).includes(:type, :status, :assigned_to).order(:id).map do |wp|
          { id: wp.id, type: wp.type&.name, subject: wp.subject, status: wp.status&.name, closed: wp.status&.is_closed,
            assignee_id: wp.assigned_to_id, assignee: wp.assigned_to, due: wp.due_date, parent_id: wp.parent_id }
        end
      end

      module ControllerCallbacks
        def self.included(base)
          base.before_action :planniq_project_items, only: :index
        end

        private

        def planniq_project_items
          return unless @project && ProjectItemsPage.ours?(format: request.format.symbol, path: request.path, identifier: @project.identifier, params:)

          # Every project's Work items looks like the global list (9 November 2026, ADR 0039): its own work and that of
          # the projects under it, grouped by project, each child one step in. The views below are no longer used.
          planniq_render_work_items(within: @project)
        end

        def planniq_project_items_by_status
          rows = ProjectItemsPage.rows(@project, User.current)
          return planniq_portfolio_items(rows) if @project.workspace_type.to_s == "portfolio"

          view = ProjectItems::VIEWS.include?(params[:view].to_s) ? params[:view].to_s : "open"
          @planniq_items = { view:, counts: ProjectItems::VIEWS.to_h { |name| [name, ProjectItems.view(rows, name, user_id: User.current.id).length] },
                             train: Attributes.kind_of(@project).to_s == "solution_train" }
          shown = ProjectItems.view(rows, view, user_id: User.current.id)
          if @planniq_items[:train]
            @planniq_items.merge!(ProjectItems.train(shown))
            render "planniq/project_items/train", layout: "base"
          else
            @planniq_items[:groups] = ProjectItems.by_status(shown, order: AgilePages.status_order)
            @planniq_items[:rows] = shown
            render "planniq/project_items/show", layout: "base"
          end
        end

        # A portfolio's own work items (OpPortfolioWorkItems): by kind, key results under their goal.
        def planniq_portfolio_items(rows)
          view = ProjectItems::PORTFOLIO_VIEWS.include?(params[:view].to_s) ? params[:view].to_s : "open"
          shown = ProjectItems.portfolio_view(rows, view)
          @planniq_items = { view:, rows: shown, groups: ProjectItems.portfolio(shown),
                             counts: ProjectItems::PORTFOLIO_VIEWS.to_h { |name| [name, ProjectItems.portfolio_view(rows, name).length] } }
          render "planniq/project_items/portfolio", layout: "base"
        end
      end
    end
  end
end
