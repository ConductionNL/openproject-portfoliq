# frozen_string_literal: true

module OpenProject
  module Planniq
    # Home as one personal grid of widgets (change home, ADRs 0022, 0023, 0037; OpHome, OpHomeSimple, OpPersonaHome*):
    # the catalogue of widgets by category, the start each role gets, Simple mode, and the rules a stored layout
    # follows. Plain Ruby, tested without Rails; AgilePages-like loading is in HomePage.
    module Home
      Widget = Struct.new(:key, :category, :size, keyword_init: true)

      SIZES = %w[third half two_thirds full].freeze
      CATEGORIES = %w[work projects team planning time collaborate nextcloud].freeze
      # key => [category, default size]. Only widgets planniq can fill from OpenProject; the twin's other widgets come
      # with the changes that build their pages. The member's start is three to a row, as OpHome draws it (ADR 0039).
      WIDGETS = {
        "assigned" => %w[work third], "due_week" => %w[work third], "overdue" => %w[work half],
        "status_per_project" => %w[work half], "mentions" => %w[work third],
        "projects" => %w[projects third], "project_status" => %w[projects half], "milestones" => %w[projects third],
        "ways_of_working" => %w[projects half], "directorates" => %w[projects full],
        "current_sprint" => %w[team two_thirds], "velocity" => %w[team third], "team_backlog" => %w[team third],
        "today_tomorrow" => %w[planning third],
        "time_week" => %w[time third],
        "news" => %w[collaborate third], "meetings" => %w[collaborate third], "activity" => %w[collaborate half],
        "welcome" => %w[collaborate third],
        "files" => %w[nextcloud third], "mail" => %w[nextcloud third]
      }.freeze

      ROLE_STARTS = {
        member: %w[assigned due_week projects time_week today_tomorrow news welcome files mail],
        product_owner: %w[current_sprint velocity team_backlog assigned due_week projects news],
        program_manager: %w[project_status milestones status_per_project overdue projects news activity],
        portfolio_manager: %w[project_status status_per_project ways_of_working directorates milestones overdue activity]
      }.freeze
      SIMPLE = %w[assigned time_week projects].freeze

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
        def normalise(layout)
          seen = {}
          Array(layout).filter_map do |item|
            key = (item["key"] || item[:key]).to_s
            next if !WIDGETS.key?(key) || seen[key]

            seen[key] = true
            size = (item["size"] || item[:size]).to_s
            { "key" => key, "size" => SIZES.include?(size) ? size : WIDGETS[key][1] }
          end
        end

        # Adds widgets at the top that are not on the page yet.
        def add(layout, keys)
          layout = normalise(layout)
          fresh = Array(keys).map(&:to_s).uniq.select { |key| WIDGETS.key?(key) && layout.none? { |w| w["key"] == key } }
          fresh.map { |key| { "key" => key, "size" => WIDGETS[key][1] } } + layout
        end

        def remove(layout, key) = normalise(layout).reject { |w| w["key"] == key.to_s }

        # The next size of a widget, round: third, half, two thirds, full.
        def next_size(size) = SIZES[(SIZES.index(size.to_s).to_i + 1) % SIZES.length]

        # Simple mode as OpHomeSimple draws it: the work across the column, hours and projects side by side under it.
        SIMPLE_SIZES = { "assigned" => "full", "time_week" => "half", "projects" => "half" }.freeze
        def simple_layout = SIMPLE.map { |key| { "key" => key, "size" => SIMPLE_SIZES[key] } }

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
