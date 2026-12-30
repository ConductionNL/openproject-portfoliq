# frozen_string_literal: true

module OpenProject
  module Planniq
    # Home as one personal grid of widgets (change home, ADRs 0022, 0023, 0037; OpHome, OpHomeSimple, OpPersonaHome*):
    # the catalogue of widgets by category, the start each role gets, Simple mode, and the rules a stored layout
    # follows. Plain Ruby, tested without Rails; AgilePages-like loading is in HomePage.
    module Home
      Widget = Struct.new(:key, :category, :size, keyword_init: true)

      SIZES = %w[third half two_thirds full].freeze
      CATEGORIES = %w[work portfolio train team control projects planning delivery time collaborate nextcloud].freeze
      # key => [category, default size], in OpHome's widget picker order: every widget of the twin, each filled from
      # OpenProject (HomeWidgets for the ones from other pages). The member's start is three to a row (ADR 0039).
      WIDGETS = {
        "quick_tasks" => %w[work third], "assigned" => %w[work third], "due_week" => %w[work third], "work_table" => %w[work two_thirds], "status_per_project" => %w[work half], "overdue" => %w[work half], "mentions" => %w[work third], "hierarchy" => %w[work half], "dependencies" => %w[work half],
        "strategic_goals" => %w[portfolio half], "portfolio_backlog" => %w[portfolio half], "portfolio_kanban" => %w[portfolio full], "lean_budget" => %w[portfolio half], "guardrails" => %w[portfolio half], "flow_metrics" => %w[portfolio third], "epics" => %w[portfolio half],
        "pi_objectives" => %w[train half], "pi_features" => %w[train half], "train_teams" => %w[train half], "pi_roadmap" => %w[train two_thirds], "pi_planner" => %w[train half],
        "current_sprint" => %w[team two_thirds], "burndown" => %w[team third], "velocity" => %w[team third], "team_backlog" => %w[team third], "team_members" => %w[team third],
        "phases" => %w[control full], "stages" => %w[control full], "earned_value" => %w[control third], "tolerances" => %w[control half], "work_packages" => %w[control half], "project_board" => %w[control third], "risks" => %w[control half],
        "projects" => %w[projects third], "project_status" => %w[projects half], "project_requests" => %w[projects third], "milestones" => %w[projects third], "members" => %w[projects third], "ways_of_working" => %w[projects half], "directorates" => %w[projects full],
        "board" => %w[planning full], "roadmap" => %w[planning half], "timelines" => %w[planning two_thirds], "team_capacity" => %w[planning half], "sprint_backlog" => %w[planning third], "calendar" => %w[planning half], "today_tomorrow" => %w[planning third],
        # Delivery (16 November 2026, design-system ADR 0039), from the global Delivery page.
        "delivery_teams" => %w[delivery two_thirds], "delivery_releases" => %w[delivery half], "delivery_prs" => %w[delivery half],
        "delivery_pipelines" => %w[delivery half], "delivery_tests" => %w[delivery third],
        "time_week" => %w[time third], "log_time" => %w[time third], "budget_per_project" => %w[time half],
        "news" => %w[collaborate third], "meetings" => %w[collaborate third], "meetings_calendar" => %w[collaborate two_thirds], "wiki_page" => %w[collaborate third], "activity" => %w[collaborate half], "welcome" => %w[collaborate third], "mood" => %w[collaborate third],
        "files" => %w[nextcloud third], "mail" => %w[nextcloud third]
      }.freeze

      ROLE_STARTS = {
        member: %w[quick_tasks mood assigned due_week projects time_week today_tomorrow news welcome files mail],
        product_owner: %w[current_sprint velocity team_backlog mood assigned due_week projects news],
        program_manager: %w[project_status milestones status_per_project mood overdue projects news activity],
        portfolio_manager: %w[project_status status_per_project ways_of_working mood directorates milestones overdue activity]
      }.freeze

      # The role names in OpenProject that give a start; the first that matches wins, in this order.
      ROLE_NAMES = {
        portfolio_manager: ["Portfolio manager", "Solution train engineer"],
        program_manager: ["Program manager", "Release train engineer", "Project owner"],
        product_owner: ["Product owner", "Service owner"]
      }.freeze

      class << self
        def role_key(role_names)
          names = Array(role_names)
          ROLE_NAMES.each { |key, list| return key if names.intersect?(list) }
          :member
        end

        def default_layout(role)
          (ROLE_STARTS[role.to_sym] || ROLE_STARTS[:member]).map { |key| { "key" => key, "size" => WIDGETS[key][1] } }
        end

        # A stored layout cleaned up: known widgets once each, with a known size.
        # A title the person gave the widget (12 November 2026): kept with its key and size, at most 80 characters.
        def own_title(item)
          title = (item["title"] || item[:title]).to_s.strip[0, 80]
          title.empty? ? {} : { "title" => title }
        end

        # A widget put on through Add widget (16 November 2026, ADR 0039) carries "tail", the order in which it was
        # added: it stays under every other widget, the later one under the earlier, until it is moved by hand.
        def normalise(layout)
          seen = {}
          list = Array(layout).filter_map do |item|
            key = (item["key"] || item[:key]).to_s
            next if !WIDGETS.key?(key) || seen[key]

            seen[key] = true
            size = (item["size"] || item[:size]).to_s
            tail = (item["tail"] || item[:tail]).to_i
            { "key" => key, "size" => SIZES.include?(size) ? size : WIDGETS[key][1] }.merge(own_title(item)).merge(tail.positive? ? { "tail" => tail } : {})
          end
          list.each_with_index.sort_by { |w, index| [w["tail"].to_i, index] }.map(&:first)
        end

        # Adds the widgets that are not on the page yet under all the others (16 November 2026, ADR 0039).
        def add(layout, keys)
          layout = normalise(layout)
          fresh = Array(keys).map(&:to_s).uniq.select { |key| WIDGETS.key?(key) && layout.none? { |w| w["key"] == key } }
          last = layout.map { |w| w["tail"].to_i }.max.to_i
          layout + fresh.each_with_index.map { |key, n| { "key" => key, "size" => WIDGETS[key][1], "tail" => last + n + 1 } }
        end

        def remove(layout, key) = normalise(layout).reject { |w| w["key"] == key.to_s }

        # The next size of a widget, round: third, half, two thirds, full.
        def next_size(size) = SIZES[(SIZES.index(size.to_s).to_i + 1) % SIZES.length]

        def by_category(keys = WIDGETS.keys)
          CATEGORIES.to_h { |category| [category, keys.select { |key| WIDGETS[key]&.first == category }] }.reject { |_, list| list.empty? }
        end

        def greeting(hour)
          return :morning if hour < 12
          return :afternoon if hour < 18

          :evening
        end

        # Monday to Friday of the week a day is in.
        def week(day)
          monday = day - (day.cwday - 1)
          (0..4).map { |i| monday + i }
        end
      end
    end
  end
end
