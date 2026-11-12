# frozen_string_literal: true

module OpenProject
  module Planniq
    # The global Work items list as the twin's OpAllWorkItems draws it (change work-items, ADR 0026). A callback on
    # OpenProject's WorkPackagesController#index renders planniq's page for exactly /work_packages in the browser,
    # without OpenProject's own parameters. The split view (/work_packages/details/...), a project's list, saved
    # queries and every other format stay OpenProject's. No core file is changed.
    module WorkItemsPage
      PATH = "/work_packages"
      CORE_PARAMS = %w[query_id query_props columns sortBy filters].freeze
      FACETS = ["Type", "Status", "Priority", "Start date"].freeze

      def self.install!
        controller = ::WorkPackagesController
        return if controller.include?(ControllerCallbacks)

        controller.include(ControllerCallbacks)
        controller.helper(::Planniq::WorkItemsHelper)
      end

      def self.ours?(format:, path:, params:)
        format.to_s == "html" && path.to_s.chomp("/") == PATH && CORE_PARAMS.none? { |key| params[key].present? }
      end

      def self.facets(rows)
        FACETS.to_h { |facet| [facet, rows.map { |row| row[:facets][facet] }.uniq.sort] }
      end

      module ControllerCallbacks
        def self.included(base)
          # After OpenProject's own callbacks, so the session's user is set (see ProjectsPage).
          base.before_action :planniq_work_items_page, only: :index
        end

        private

        def planniq_work_items_page
          return unless WorkItemsPage.ours?(format: request.format.symbol, path: request.path, params:)

          planniq_render_work_items
        end

        # within: a project, whose Work items is the same list for its own work and that of the projects under it
        # (9 November 2026, ADR 0039); nil for the global list.
        def planniq_render_work_items(within: nil)
          @planniq_within = within
          state = WorkItemRows::STATES.include?(params[:state].to_s) ? params[:state].to_s : "open"
          @planniq_state = state
          loaded = WorkItemRows.load(user: User.current, state:, within:)
          view = WorkItemRows::VIEWS.include?(params[:view].to_s) ? params[:view].to_s : "open"
          entries = loaded[:entries]
          @planniq_counts = WorkItemRows::VIEWS.to_h { |name| [name, WorkItemRows.view(entries, name, user_id: User.current.id).length] }
          @planniq_release = WorkItemRows.release_epic(entries.map { |e| e.is_a?(WorkItemRows::Entry) ? e : WorkItemRows::Entry.new(**e) })&.subject
          @planniq_counts["open"] = loaded[:total]
          built = WorkItemRows.build(WorkItemRows.view(entries, view, user_id: User.current.id), loaded[:projects], gather_loose: within.nil?)
          @planniq_group_by = WorkItemRows::GROUP_BY.include?(params[:group].to_s) ? params[:group].to_s : "project"
          built = WorkItemRows.regroup(built, @planniq_group_by, loaded[:projects])
          @planniq_view = view
          @planniq_groups = built[:groups]
          @planniq_rows = built[:rows]
          @planniq_total = loaded[:total]
          @planniq_facets = WorkItemsPage.facets(built[:rows])
          @planniq_assignees = ::User.where(id: built[:rows].filter_map { |row| row[:assignee_id] }.uniq).index_by(&:id)
          # Saved global queries a person may open, without OpenProject's hidden system queries.
          queries = ::Query.where(project_id: within&.id).where("public = ? OR user_id = ?", true, User.current.id)
          queries = queries.where(hidden: false) if ::Query.column_names.include?("hidden")
          @planniq_queries = queries.order(:name).to_a
          render "planniq/work_items/index", layout: within ? "base" : "no_menu"
        end
      end
    end
  end
end
