# frozen_string_literal: true

module OpenProject
  module Planniq
    # The widgets a person adds to a project's Overview (OpProjectOverview), as on Home: each about that project and
    # what is under it. Most are Home's own widgets with the project as their context (HomeWidgets.within); Project
    # health, Overdue, Milestones, Activity, News, Meetings, Hours and Budget are the project's own. Needs Rails for `data`.
    module ProjectWidgets
      SIZES = %w[third half two_thirds full].freeze
      CATEGORIES = %w[health work planning control team money collaborate].freeze
      # key => [category, default size]
      WIDGETS = {
        "project_health" => %w[health third],
        "work_table" => %w[work two_thirds], "overdue" => %w[work half], "hierarchy" => %w[work half], "dependencies" => %w[work half],
        "milestones" => %w[planning third], "board" => %w[planning full], "roadmap" => %w[planning half], "calendar" => %w[planning half],
        "phases" => %w[control full], "stages" => %w[control full], "earned_value" => %w[control third], "tolerances" => %w[control half],
        "work_packages" => %w[control half], "project_board" => %w[control third], "risks" => %w[control half],
        "current_sprint" => %w[team two_thirds], "burndown" => %w[team third], "velocity" => %w[team third], "sprint_backlog" => %w[team third],
        "team_members" => %w[team third], "members" => %w[team third], "project_hours" => %w[team half],
        "budget_per_project" => %w[money half],
        "activity" => %w[collaborate half], "news" => %w[collaborate third], "meetings" => %w[collaborate third], "wiki_page" => %w[collaborate third]
      }.freeze
      DEFAULT = %w[project_health milestones risks].freeze
      TEAM = %w[current_sprint burndown velocity sprint_backlog team_members].freeze
      LIST = 6

      module_function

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

      def add(layout, keys)
        layout = normalise(layout)
        fresh = Array(keys).map(&:to_s).uniq.select { |key| WIDGETS.key?(key) && layout.none? { |w| w["key"] == key } }
        fresh.map { |key| { "key" => key, "size" => WIDGETS[key][1] } } + layout
      end

      def default_layout = DEFAULT.map { |key| { "key" => key, "size" => WIDGETS[key][1] } }

      def by_category = CATEGORIES.to_h { |c| [c, WIDGETS.select { |_, (cat, _)| cat == c }.keys] }

      def layout_for(user, project)
        stored = ::Planniq::ProjectLayout.find_by(user_id: user.id, project_id: project.id)
        stored&.layout.present? ? normalise(stored.layout) : default_layout
      end

      # { key => data } of the widgets on a person's Overview of a project; a widget that fails gets { error: true }.
      def data(user, project, keys, today: Date.today)
        team = nil
        HomeWidgets.within(project) do
          keys.to_h do |key|
            [key, load(key, user, project, today) { team ||= team_of(project, user) }]
          rescue StandardError => e
            Rails.logger.error("[openproject-planniq] Project widget #{key}: #{e.class}: #{e.message}")
            [key, { error: true }]
          end
        end
      end

      def team_of(project, user)
        Attributes.kind_of(project) == :scrum_team ? { project:, team: AgilePages.team(project, user) } : { project: nil }
      end

      def scope(project) = [project.id] + project.descendants.where(active: true).pluck(:id)

      def load(key, user, project, today)
        return yield if TEAM.include?(key)

        ids = scope(project)
        open = ::WorkPackage.visible(user).where(project_id: ids).joins(:status).where(statuses: { is_closed: false })
        case key
        when "project_health" then ProjectHealth.score(ProjectHealth.facts(project, user, today:)).merge(project:)
        when "overdue"
          late = open.where(due_date: ...today)
          { items: late.includes(:project, :type, :assigned_to).order(:due_date).limit(LIST).to_a, total: late.count }
        when "milestones"
          { items: ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { is_milestone: true }).where(due_date: today..)
                                .includes(:project).order(:due_date).limit(LIST).to_a }
        when "activity"
          wps = ::WorkPackage.visible(user).where(project_id: ids).select(:id)
          { items: ::Journal.where(journable_type: "WorkPackage", journable_id: wps).includes(:user, :journable).order(created_at: :desc).limit(LIST).to_a }
        when "news" then { items: ::News.where(project_id: ids).order(created_at: :desc).limit(4).to_a }
        when "meetings"
          meetings = defined?(::Meeting) ? ::Meeting.visible(user).where(project_id: ids).where(start_time: Time.current..).order(:start_time).limit(5).to_a : []
          { items: meetings }
        when "project_hours"
          month = today.beginning_of_month..today
          hours = ::TimeEntry.where(project_id: ids, spent_on: month).group(:user_id).sum(:hours)
          users = ::User.where(id: hours.keys).index_by(&:id)
          { month: today, rows: hours.filter_map { |id, h| users[id] && { user: users[id], hours: h.to_f.round(1) } }.sort_by { |r| -r[:hours] }.first(8),
            total: hours.values.sum.to_f.round(1) }
        when "budget_per_project"
          line = MoneyPages.finances(user, all: true)[:lines].find { |l| l[:id] == project.id }
          { lines: line ? [line] : [] }
        else
          HomeWidgets.load(key, user, today:)
        end
      end
    end
  end
end
