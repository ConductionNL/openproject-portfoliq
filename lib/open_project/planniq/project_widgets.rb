# frozen_string_literal: true

module OpenProject
  module Planniq
    # The widgets a person adds to a project's Overview (OpProjectOverview), as on Home: each about that project and
    # what is under it. Which widgets a project offers depends on what it is (`available`): a portfolio its goals and
    # lean budget, a train its PI, a Scrum team its sprint, a staged project its stages, a phased one its phases. Most are Home's own widgets with the project as their context (HomeWidgets.within); Project
    # health, Overdue, Milestones, Activity, News, Meetings, Hours and Budget are the project's own. Needs Rails for `data`.
    module ProjectWidgets
      SIZES = %w[third half two_thirds full].freeze
      CATEGORIES = %w[health portfolio train sprint work delivery planning control team money collaborate].freeze
      # key => [category, default size]
      WIDGETS = {
        "project_health" => %w[health third],
        "strategic_goals" => %w[portfolio half], "portfolio_backlog" => %w[portfolio half], "portfolio_kanban" => %w[portfolio full],
        "lean_budget" => %w[portfolio half], "guardrails" => %w[portfolio half], "flow_metrics" => %w[portfolio third], "epics" => %w[portfolio half],
        "pi_objectives" => %w[train half], "pi_features" => %w[train half], "train_teams" => %w[train half], "pi_roadmap" => %w[train two_thirds],
        "pi_planner" => %w[train half],
        "work_table" => %w[work two_thirds], "overdue" => %w[work half], "hierarchy" => %w[work half], "dependencies" => %w[work half],
        # Delivery (16 November 2026, design-system ADR 0039): on a project with Delivery in its menu.
        "delivery_overview" => %w[delivery half], "delivery_releases" => %w[delivery half], "delivery_prs" => %w[delivery half],
        "delivery_pipelines" => %w[delivery half], "delivery_tests" => %w[delivery third],
        "milestones" => %w[planning third], "board" => %w[planning full], "roadmap" => %w[planning half], "calendar" => %w[planning half],
        "phases" => %w[control full], "stages" => %w[control full], "earned_value" => %w[control third], "tolerances" => %w[control half],
        "work_packages" => %w[control half], "project_board" => %w[control third], "risks" => %w[control half],
        "current_sprint" => %w[sprint two_thirds], "burndown" => %w[sprint third], "velocity" => %w[sprint third], "sprint_backlog" => %w[sprint third],
        "team_members" => %w[sprint third], "members" => %w[team third], "project_hours" => %w[team half],
        "budget_per_project" => %w[money half],
        "activity" => %w[collaborate half], "news" => %w[collaborate third], "meetings" => %w[collaborate third], "wiki_page" => %w[collaborate third],
        # The Meetings calendar and a Text of your own (16 November 2026, design-system ADR 0039).
        "meetings_calendar" => %w[collaborate two_thirds], "custom_text" => %w[collaborate third]
      }.freeze
      DEFAULT = %w[project_health milestones risks].freeze
      # The start per kind of project: what it is about first.
      DEFAULTS = {
        portfolio: %w[project_health strategic_goals lean_budget], train: %w[project_health pi_objectives pi_features],
        team: %w[project_health current_sprint burndown], staged: %w[project_health stages earned_value], other: DEFAULT,
        simple: %w[work_table overdue members]
      }.freeze
      KIND_ONLY = {
        portfolio: %w[strategic_goals portfolio_backlog portfolio_kanban lean_budget guardrails flow_metrics epics],
        train: %w[pi_objectives pi_features train_teams pi_roadmap pi_planner],
        team: %w[current_sprint burndown velocity sprint_backlog team_members],
        staged: %w[stages earned_value tolerances work_packages project_board],
        phased: %w[phases]
      }.freeze
      TEAM = %w[current_sprint burndown velocity sprint_backlog team_members].freeze
      DELIVERY = %w[delivery_overview delivery_releases delivery_prs delivery_pipelines delivery_tests].freeze
      LIST = 6

      module_function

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

      def add(layout, keys)
        layout = normalise(layout)
        fresh = Array(keys).map(&:to_s).uniq.select { |key| WIDGETS.key?(key) && layout.none? { |w| w["key"] == key } }
        last = layout.map { |w| w["tail"].to_i }.max.to_i
        layout + fresh.each_with_index.map { |key, n| { "key" => key, "size" => WIDGETS[key][1], "tail" => last + n + 1 } }
      end

      # What a project is, for its widgets: :portfolio, :train, :team, or :project with the traits :staged and :phased.
      # traits: { kind:, staged:, phased: } (plain Ruby; `traits` reads it from OpenProject).
      def offered(traits)
        kinds = [traits[:kind]]
        kinds << :staged if traits[:staged]
        kinds << :phased if traits[:phased]
        hidden = KIND_ONLY.reject { |k, _| kinds.include?(k) }.values.flatten
        hidden += DELIVERY unless traits[:delivers]
        WIDGETS.keys - hidden
      end

      # What the health plant is about (8 November 2026): a portfolio's health, a program's, a train's, a team's or
      # a project's. kind: Attributes.kind_of.
      def noun(kind)
        case kind&.to_sym
        when :portfolio then "portfolio"
        when :program then "program"
        when :release_train, :solution_train then "train"
        when :scrum_team then "team"
        else "project"
        end
      end

      def start(traits)
        key = if traits[:kind] == :project && traits[:staged] then :staged else traits[:kind] end
        DEFAULTS.fetch(key, DEFAULT)
      end

      def traits(project)
        kind = Attributes.kind_of(project)&.to_sym
        kind = if kind == :portfolio || project.workspace_type.to_s == "portfolio" then :portfolio
               elsif %i[release_train solution_train].include?(kind) then :train
               elsif %i[scrum_team].include?(kind) then :team
               elsif kind == :simple_project then :simple
               else :project
               end
        { kind:, staged: kind == :project && ::Planniq::Stage.of(project).exists?,
          phased: kind == :project && ::Project::Phase.where(project:, active: true).exists?,
          # as the project menu offers Delivery
          delivers: !%i[program solution_train simple_project].include?(Attributes.kind_of(project)&.to_sym) }
      end

      # A simple project starts with its work items table across the page (10 November 2026): its list is the point.
      def default_layout(traits = { kind: :project })
        start(traits).map { |key| { "key" => key, "size" => traits[:kind] == :simple && key == "work_table" ? "full" : WIDGETS[key][1] } }
      end

      def by_category(keys = WIDGETS.keys) = CATEGORIES.to_h { |c| [c, WIDGETS.select { |k, (cat, _)| cat == c && keys.include?(k) }.keys] }.reject { |_, l| l.empty? }

      def layout_for(user, project, traits = self.traits(project))
        stored = ::Planniq::ProjectLayout.find_by(user_id: user.id, project_id: project.id)
        offered = offered(traits)
        layout = stored&.layout.present? ? normalise(stored.layout) : default_layout(traits)
        layout.select { |w| offered.include?(w["key"]) }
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
        %i[scrum_team].include?(Attributes.kind_of(project)&.to_sym) ? { project:, team: AgilePages.team(project, user) } : { project: nil }
      end

      # The Meetings calendar (16 November 2026, ADR 0039): the working weeks from WEEKS_BACK before this one to
      # WEEKS_ON after it, each with its meetings at their time; the widget shows this week and ‹ › go between them.
      WEEKS_BACK = 4
      WEEKS_ON = 8

      def meeting_calendar(meetings, user, today)
        zone = user.respond_to?(:time_zone) && user.time_zone || Time.zone
        first = WidgetBoards.monday(today, -WEEKS_BACK)
        last = WidgetBoards.monday(today, WEEKS_ON) + 5
        list = meetings ? meetings.where(start_time: zone.local(first.year, first.month, first.day)..zone.local(last.year, last.month, last.day)).includes(:project).order(:start_time).to_a : []
        list = list.reject { |m| m.respond_to?(:templated?) && m.templated? }
        rows = list.map do |m|
          start = m.start_time.in_time_zone(zone)
          { meeting: m, title: m.title, start:, finish: m.respond_to?(:duration) && m.duration ? start + (m.duration.to_f * 3600) : nil }
        end
        now = Time.current.in_time_zone(zone)
        weeks = (-WEEKS_BACK..WEEKS_ON).map do |offset|
          monday = WidgetBoards.monday(today, offset)
          { monday:, offset:, days: WidgetBoards.meeting_week(rows, monday:, now:) }
        end
        { weeks:, kinds: (WidgetBoards::KINDS - [:other]) + (rows.any? { |r| WidgetBoards.meeting_kind(r[:title]) == :other } ? [:other] : []) }
      end

      def scope(project) = [project.id] + project.descendants.where(active: true).pluck(:id)

      def load(key, user, project, today)
        return yield if TEAM.include?(key)
        return DeliveryWidgets.load(key, user, project, today:) if DELIVERY.include?(key)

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
        when "meetings_calendar" then meeting_calendar(defined?(::Meeting) ? ::Meeting.visible(user).where(project_id: ids) : nil, user, today)
        when "custom_text" then { project:, body: ::Planniq::ProjectText.find_by(user_id: user.id, project_id: project.id)&.body }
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
