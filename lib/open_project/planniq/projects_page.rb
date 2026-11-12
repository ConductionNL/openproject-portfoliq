# frozen_string_literal: true

module OpenProject
  module Planniq
    # The Projects list as the twin's OpProjects draws it (change projects-list, ADR 0024). A callback on OpenProject's
    # ProjectsController#index renders planniq's page for a bare HTML request; a request with OpenProject's own query
    # parameters, and every other format (CSV, XLS, PDF, turbo streams), stays OpenProject's, so saved lists, exports
    # and integrations keep working. No core file is changed.
    module ProjectsPage
      # Parameters that belong to OpenProject's own list. Any of them sends the request to OpenProject.
      CORE_PARAMS = %w[query_id filters columns sortBy page per_page].freeze
      # Above this many projects the filter works on the server and the list pages.
      BROWSER_LIMIT = 500
      FACETS = ["Way of working", "Label", "Lead", "Status", "Portfolio", "Finishes"].freeze

      def self.install!
        controller = ::ProjectsController
        return if controller.include?(ControllerCallbacks)

        controller.include(ControllerCallbacks)
        controller.helper(::Planniq::ProjectsHelper)
        controller.helper(::Planniq::AgileHelper)
        controller.helper(::Planniq::MoneyHelper)
      end

      # Whether planniq answers this request: a browser asking for the page, without OpenProject's own parameters.
      def self.ours?(format:, params:)
        format.to_s == "html" && CORE_PARAMS.none? { |key| params[key].present? }
      end

      # The facet values in the order of the twin, from the rows: { "Status" => ["On track", ...], ... }.
      def self.facets(rows)
        FACETS.to_h { |facet| [facet, rows.filter_map { |row| row[:facets][facet] }.uniq.sort_by { |v| facet_order(facet, v) }] }
      end

      # The rows left after the server-side filter (above BROWSER_LIMIT), with thematiq's facet keys.
      def self.filtered(rows, facets, filter)
        return rows unless filter && defined?(OpenProject::Thematiq::Components)

        components = OpenProject::Thematiq::Components
        off = components.switched_off(components.facets(facets), filter)
        rows.reject do |row|
          off.any? { |key, values| row[:facets].any? { |name, value| components.key(name) == key && values.include?(value) } }
        end
      end

      def self.facet_order(facet, value)
        case facet
        when "Status" then [ProjectRows::STATUS.values.index(value) || 99, value]
        when "Finishes" then [{ "Long-lived" => 1, ProjectRows::NO_DATE => 2 }.fetch(value, 0), value]
        else [0, value.to_s.downcase]
        end
      end

      module ControllerCallbacks
        def self.included(base)
          # After OpenProject's own callbacks, so the session's user is set (a prepended callback would see the anonymous user).
          base.before_action :planniq_projects_page, only: :index
        end

        private

        def planniq_projects_page
          return unless ProjectsPage.ours?(format: request.format.symbol, params:)

          @planniq_all = User.current.admin? && params[:all].present?
          # Grouped by portfolio, by portfolio phase (?group=portfolio_phase) or by the phase each project is in
          # (?group=phase), 12 November 2026.
          @planniq_group_by = %w[phase portfolio_phase none].include?(params[:group]) ? params[:group] : "portfolio"
          built = ProjectRows.build(ProjectRows.load(user: User.current, archived: true, all: @planniq_all), by: @planniq_group_by)
          rows = built[:rows]
          @planniq_groups = built[:groups]
          @planniq_rows = rows
          @planniq_facets = ProjectsPage.facets(rows)
          @planniq_server_filter = rows.length > BROWSER_LIMIT
          rows = @planniq_rows = ProjectsPage.filtered(rows, @planniq_facets, params[:filter]) if @planniq_server_filter
          @planniq_views = ::ProjectQuery.visible(User.current).order(:name).to_a
          @planniq_my_views = Preferences.read(User.current, :planniq_project_views)
          @planniq_leads = ::User.where(id: rows.filter_map { |row| row[:lead_id] }.uniq).index_by(&:id)
          @choices = WaysOfWorking::CHOICES
          @ways = WaysOfWorking::WAYS
          @parents = ::Project.allowed_to(User.current, :add_subprojects).order(:name).to_a
          @parent_id = params[:parent_id]
          # The tabs (OpProjects): All is the list; the others read the same projects.
          @planniq_tab = ProjectTabs.tab(params[:tab])
          @planniq_tabs = begin
            ProjectTabs.load(User.current, built[:rows].map { |r| r[:id] }, @planniq_tab, all: @planniq_all)
          rescue StandardError => e
            Rails.logger.error("[openproject-planniq] Project tabs: #{e.class}: #{e.message}")
            { counts: {} }
          end
          render "planniq/projects/index", layout: "no_menu"
        end
      end
    end
  end
end
