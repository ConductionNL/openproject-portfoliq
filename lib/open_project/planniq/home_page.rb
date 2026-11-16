# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Home and the profile in the running OpenProject (change home, ADRs 0022, 0023, 0037). A callback on
    # OpenProject's Home renders planniq's grid for a signed-in person; My page becomes the profile. Each widget's data
    # comes from OpenProject, loaded only for the widgets on the page. The rules are in Home. Needs Rails.
    module HomePage
      LIST = 5
      DUE_LIST = 4
      PROJECT_LIST = 3
      LOG_TYPES = %w[Risk Issue Decision Lesson].freeze
      TEAM = %w[current_sprint velocity team_backlog burndown team_members sprint_backlog].freeze

      class << self
        def install!
          install(::HomescreenController, HomeCallbacks)
          install(::My::PageController, ProfileCallbacks) if defined?(::My::PageController)
        end

        # The person's role names over all their projects.
        def role_names(user) = ::Member.where(user_id: user.id).joins(:roles).distinct.pluck("roles.name")

        # { layout:, stored: } of a person: their own, or the start of their role. There is no simplified mode: who
        # wants less removes widgets.
        def layout_for(user)
          stored = ::Planniq::HomeLayout.find_by(user_id: user.id)
          layout = stored&.layout.present? ? Home.normalise(stored.layout) : Home.default_layout(Home.role_key(role_names(user)))
          { layout:, role: Home.role_key(role_names(user)), stored: stored.present? }
        end

        # The data of the widgets with these keys; a widget that fails gets { error: true } and the others still show.
        def data(user, keys, today: Date.today)
          crew = nil
          keys.to_h do |key|
            [key, if TEAM.include?(key) then (crew ||= team(user))
                  elsif HomeWidgets.handles?(key) then HomeWidgets.load(key, user, today:)
                  elsif DeliveryWidgets.handles?(key) then DeliveryWidgets.load(key, user, nil, today:)
                  else load(key, user, today)
                  end]
          rescue StandardError => e
            Rails.logger.error("[openproject-planniq] Home widget #{key}: #{e.class}: #{e.message}")
            [key, { error: true }]
          end
        end

        def summary(user, today: Date.today)
          open = open_work(user).where(assigned_to: user)
          { open: open.count, due: open.where(due_date: Home.week(today).first..Home.week(today).last).count,
            mentions: mentions(user).where(read_ian: false).count,
            hours: ::TimeEntry.where(user:, spent_on: today).sum(:hours).to_f }
        end

        # The profile: roles per project, counts, activity and the person's week.
        def profile(user, today: Date.today)
          members = ::Member.where(user_id: user.id, entity_id: nil).includes(:project, :roles).to_a.select { |m| m.project&.active? }
          # A role that says something: being a plain member of a project is not one.
          members = members.reject { |m| m.roles.map(&:name) == ["Member"] }.presence || members
          settings = Attributes.read
          mine = open_work(user).where(assigned_to: user)
          week = Home.week(today)
          {
            members: members.sort_by { |m| m.project.lft },
            kinds: members.to_h { |m| [m.project_id, Hierarchy.label(Attributes.kind_of(m.project, settings))] },
            roles: members.sum { |m| m.roles.length },
            due: mine.where(due_date: week.first..week.last).count,
            allocated: allocated(user),
            open: mine.count,
            projects: members.length,
            week: time_week(user, today),
            about: about(user),
            activity: ::Journal.where(user_id: user.id, journable_type: "WorkPackage").order(created_at: :desc).limit(10)
                               .includes(:journable).to_a.select { |j| j.journable&.visible?(user) }
          }
        end

        private

        # What the person says about themselves, from Account settings, with the team they belong to.
        def about(user)
          fields = AccountPage.fields(user).to_h { |f| [f[:name], f[:value].presence] }
          fields.merge("Home team" => PeoplePage.homes([user])[user.id]).compact
        end

        # The person's allocation over the next two weeks, as People shows it; nil when not planned.
        def allocated(user)
          row = ResourcesPage.load(user)[:people].find { |r| r[:user].id == user.id }
          row && People.allocated(row[:weeks].first(2))
        rescue StandardError
          nil
        end

        def install(controller, callbacks)
          return if controller.include?(callbacks)

          controller.include(callbacks)
          controller.helper(::Planniq::ProjectsHelper)
          controller.helper(::Planniq::MoneyHelper)
          controller.helper(::Planniq::AgileHelper)
          controller.helper(::Planniq::HomeHelper)
        end

        def open_work(user) = ::WorkPackage.visible(user).joins(:status).where(statuses: { is_closed: false })

        def my_project_ids(user) = ::Member.where(user_id: user.id).joins(:project).merge(::Project.active).distinct.pluck(:project_id)

        def mentions(user) = ::Notification.where(recipient_id: user.id, reason: :mentioned)

        def load(key, user, today)
          case key
          when "assigned"
            scope = open_work(user).where(assigned_to: user)
            { items: scope.includes(:project, :status, :type).order(::WorkPackage.arel_table[:due_date].asc.nulls_last).limit(LIST).to_a, total: scope.count }
          when "due_week"
            week = Home.week(today)
            kept = ::Type.where.not(name: LOG_TYPES).select(:id)
            items = open_work(user).where(assigned_to: user, due_date: week.first..week.last, type_id: kept).includes(:project, :type).order(:due_date).limit(DUE_LIST).to_a
            { days: week.map { |day| [day, items.select { |wp| wp.due_date == day }] } }
          when "overdue"
            scope = open_work(user).where(project_id: my_project_ids(user)).where(due_date: ...today)
            { items: scope.includes(:project, :type, :assigned_to).order(:due_date).limit(LIST).to_a, total: scope.count }
          when "status_per_project" then status_per_project(user)
          when "mentions"
            { items: mentions(user).includes(:resource).order(created_at: :desc).limit(6).to_a }
          when "projects", "project_status" then projects(user, key)
          when "milestones"
            items = ::WorkPackage.visible(user).where(project_id: my_project_ids(user)).joins(:type).where(types: { is_milestone: true })
                                 .where(due_date: today..).includes(:project).order(:due_date).limit(6).to_a
            { items: }
          when "ways_of_working" then ways_of_working(user)
          when "directorates" then directorates(user)
          when "today_tomorrow" then today_tomorrow(user, today)
          when "time_week" then time_week(user, today)
          when "news" then { items: ::News.latest_for(user, count: 4).to_a }
          when "meetings" then { items: meetings(user).where(start_time: Time.current..).order(:start_time).limit(5).to_a }
          # The Meetings calendar (16 November 2026, design-system ADR 0039): your meetings, week by week.
          when "meetings_calendar" then ProjectWidgets.meeting_calendar(meetings(user), user, today)
          when "activity"
            ids = ::WorkPackage.visible(user).where(project_id: my_project_ids(user)).select(:id)
            { items: ::Journal.where(journable_type: "WorkPackage", journable_id: ids).includes(:user, :journable).order(created_at: :desc).limit(LIST).to_a }
          when "welcome"
            own = ::Planniq::HomeLayout.find_by(user_id: user.id)
            { title: own&.text_title.presence || Setting.welcome_title.presence, text: own&.text_body.presence || Setting.welcome_text.presence,
              own: own&.text_body.present? || own&.text_title.present? }
          when "mood" then mood(user, today)
          when "quick_tasks" then quick_tasks(user)
          when "files", "mail" then { connected: nextcloud? }
          end
        end

        # How are we feeling today? (9 November 2026): the person's own mood of today, the counts of today, how many
        # people answered these days, and the average of the last five working days, today last. Who said what never leaves here.
        # Quick tasks (10 November 2026): the simple projects you are a member of and may add to, the open work of the
        # first, newest first, and the projects a task can move to, where it becomes one of their work items.
        QUICK = 8

        public def quick_projects(user)
          ::Project.active.where(id: my_project_ids(user)).order(:name).select do |project|
            Attributes.simple?(project) && user.allowed_in_project?(:add_work_packages, project)
          end
        end

        def quick_tasks(user)
          homes = quick_projects(user)
          home = homes.first
          return { homes:, home: nil, items: [], total: 0, targets: [] } unless home

          scope = open_work(user).where(project_id: home.id)
          targets = ::Project.active.where(id: my_project_ids(user)).order(:name).reject do |project|
            Attributes.simple?(project) || project.respond_to?(:workspace_type) && %w[portfolio program].include?(project.workspace_type.to_s) ||
              !user.allowed_in_project?(:add_work_packages, project)
          end
          { homes:, home:, items: scope.order(created_at: :desc, id: :desc).limit(QUICK).to_a, total: scope.count, targets: }
        end

        def mood(user, today)
          moods = ::Planniq::Mood::MOODS
          of_day = ::Planniq::Mood.where(day: today).group(:mood).count
          days = []
          d = today
          while days.length < 5
            days.unshift(d) unless d.saturday? || d.sunday?
            d -= 1
          end
          scores = ::Planniq::Mood.where(day: days).pluck(:day, :mood).group_by(&:first)
          trend = days.map { |day| list = scores[day]; [day, list ? (list.sum { |_, m| ::Planniq::Mood.score(m) }.to_f / list.length).round(1) : nil] }
          { mine: ::Planniq::Mood.find_by(user_id: user.id, day: today)&.mood, counts: moods.to_h { |m| [m, of_day[m].to_i] },
            total: of_day.values.sum, people: [::Planniq::Mood.where(day: days).distinct.count(:user_id), of_day.values.sum].max, trend: }
        end

        def status_per_project(user)
          ids = my_project_ids(user)
          counts = open_work(user).where(project_id: ids).group(:project_id, "statuses.name").count
          names = ::Project.where(id: counts.keys.map(&:first).uniq).pluck(:id, :name).to_h
          rows = counts.group_by { |(project, _), _| project }.map do |project, pairs|
            { project: names[project], counts: pairs.to_h { |(_, status), n| [status, n] } }
          end
          { rows: rows.sort_by { |row| -row[:counts].values.sum }.first(6) }
        end

        def open_counts(user, row) = open_work(user).where(project_id: row[:id]).count

        def projects(user, key)
          ids = my_project_ids(user)
          rows = ProjectRows.build(ProjectRows.load(user:, archived: false))[:rows].select { |row| ids.include?(row[:id]) }
          rows = rows.select { |row| row[:lead_id] == user.id }.presence || rows if key == "project_status"
          roles = ::Member.where(user_id: user.id, project_id: ids).includes(:roles).to_h { |m| [m.project_id, m.roles.map(&:name).join(", ")] }
          rows = rows.sort_by { |row| [row[:lead_id] == user.id || roles[row[:id]].to_s.match?(/owner|manager/i) ? 0 : 1, row[:status_key] == :requested ? 1 : 0, -open_counts(user, row)] } if key == "projects"
          shown = rows.first(key == "projects" ? PROJECT_LIST : LIST)
          shown_ids = shown.map { |row| row[:id] }
          # Per project its open work and its next milestone, as OpHome's line under the name says them.
          open = open_work(user).where(project_id: shown_ids).group(:project_id).count
          milestones = ::WorkPackage.visible(user).where(project_id: shown_ids, due_date: Date.today..).joins(:type)
                                    .where(types: { is_milestone: true }).order(:due_date).to_a.group_by(&:project_id).transform_values(&:first)
          { rows: shown, roles:, total: rows.length, open:, milestones: }
        end

        def ways_of_working(user)
          settings = Attributes.read
          ids = ::Project.visible(user).active.ids
          values = ProjectRows.attribute_values(ids, settings)
          people = ::Member.where(project_id: ids).distinct.group(:project_id).count(:user_id)
          rows = values.group_by { |_, v| v[:way] }.filter_map do |way, pairs|
            next if way.nil?

            teams, projects = pairs.partition { |_, v| %i[scrum_team].include?(v[:level]) }
            { way: WaysOfWorking.way(way)&.label || way.to_s, projects: projects.length, teams: teams.length,
              users: pairs.sum { |id, _| people[id].to_i } }
          end
          total = rows.sum { |row| row[:users] }
          { rows: rows.sort_by { |row| -row[:users] }.map { |row| row.merge(share: total.zero? ? 0 : (row[:users] * 100.0 / total).round) } }
        end

        def directorates(user)
          field = ::ProjectCustomField.find_by(name: Demo::DG_FIELD)
          return { rows: [] } unless field

          ids = ::Project.visible(user).active.ids
          values = ::CustomValue.where(customized_type: "Project", customized_id: ids, custom_field_id: field.id).where.not(value: [nil, ""]).pluck(:customized_id, :value)
          options = field.custom_options.pluck(:id, :value).to_h
          projects = ::Project.where(id: values.map(&:first)).pluck(:id, :workspace_type).to_h
          people = ::Member.where(project_id: values.map(&:first)).group(:project_id).distinct.count(:user_id)
          rows = values.group_by { |_, value| options[value.to_i] || value }.map do |dg, pairs|
            { dg:, portfolios: pairs.count { |id, _| projects[id] == "portfolio" }, projects: pairs.count { |id, _| projects[id] != "portfolio" },
              users: pairs.sum { |id, _| people[id].to_i } }
          end
          { rows: rows.sort_by { |row| [-row[:projects], row[:dg].to_s] } }
        end

        # The person's Scrum team, the one with sprints first.
        def team(user)
          ids = my_project_ids(user)
          values = ProjectRows.attribute_values(ids, Attributes.read)
          teams = ids.select { |pid| values.dig(pid, :level) == :scrum_team }
          id = teams.find { |pid| ::Sprint.where(project_id: pid).exists? } || teams.first
          project = id && ::Project.find(id)
          project ? { project:, team: AgilePages.team(project, user) } : { project: nil }
        end

        def today_tomorrow(user, today)
          days = [today, today + 1]
          meetings = meetings(user).where(start_time: today.beginning_of_day..(today + 1).end_of_day).order(:start_time).to_a
          work = open_work(user).where(assigned_to: user, due_date: days).includes(:project, :type).to_a
          { days: days.map { |day| [day, meetings.select { |m| m.start_time.to_date == day }, work.select { |wp| wp.due_date == day }] } }
        end

        def time_week(user, today)
          week = Home.week(today)
          entries = ::TimeEntry.where(user:, spent_on: week.first..week.last).includes(:entity, :project).order(spent_on: :desc, created_at: :desc).to_a
          { days: week.map { |day| [day, entries.select { |e| e.spent_on == day }.sum { |e| e.hours.to_f }] },
            total: entries.sum { |e| e.hours.to_f }, latest: entries.first(4) }
        end

        def meetings(user)
          return ::Meeting.none unless defined?(::Meeting)

          ::Meeting.visible(user).not_templated
        rescue StandardError
          ::Meeting.none
        end

        def nextcloud?
          defined?(::Storages::NextcloudStorage) && ::Storages::NextcloudStorage.exists?
        end
      end

      # Home for a signed-in person; OpenProject's welcome page stays for who is not signed in.
      module HomeCallbacks
        def self.included(base)
          base.before_action :planniq_home, only: :index
        end

        private

        def planniq_home
          return if params[:classic].present? || !User.current.logged? || !request.format.html?

          @planniq_home = HomePage.layout_for(User.current)
          @planniq_data = HomePage.data(User.current, @planniq_home[:layout].map { |w| w["key"] })
          @planniq_summary = HomePage.summary(User.current)
          render "planniq/home/show", layout: "base"
        end
      end

      # My page, from the account menu, is the tab My role of People (10 November 2026, ADR 0039).
      module ProfileCallbacks
        def self.included(base)
          base.before_action :planniq_profile, only: :show
        end

        private

        def planniq_profile
          return if params[:classic].present? || !request.format.html?

          redirect_to planniq_people_path(tab: "role")
        end
      end
    end
  end
end
