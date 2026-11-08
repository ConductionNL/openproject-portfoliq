# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # A project's overview as the twin draws it (change project-overview, ADR 0025): the frame of its way of working on
    # top (phases or stages with their gates), then the cards every project has (description, work items by status,
    # members, milestones, latest activity) and its subprojects. A callback on OpenProject's overview renders planniq's
    # page for a project with a way of working that has phases; any other project keeps OpenProject's grid of widgets.
    module ProjectOverview
      ACTIVITY = 12

      # Work items by status, open ones first, then by count: [[status, count, closed], ...]. Plain Ruby.
      def self.by_status(rows)
        rows.group_by { |row| [row[:status], row[:closed]] }
            .map { |(status, closed), items| [status, items.length, closed] }
            .sort_by { |status, count, closed| [closed ? 1 : 0, -count, status.to_s] }
      end

      # Journal entries grouped by day, newest first: [[date, [entries]], ...]. Plain Ruby.
      def self.by_day(entries)
        entries.sort_by { |entry| entry[:at] }.reverse.group_by { |entry| entry[:at].to_date }.to_a
      end

      def self.install!
        controller = ::Overviews::OverviewsController
        return if controller.include?(ControllerCallbacks)

        controller.include(ControllerCallbacks)
        controller.helper(::Planniq::ProjectsHelper)
        controller.helper(::Planniq::AgileHelper)
        controller.helper(::Planniq::PortfoliosHelper)
        controller.helper(::Planniq::MoneyHelper)
        controller.helper(::Planniq::HomeHelper)
      end

      # Everything the page shows, from OpenProject. Needs Rails.
      def self.load(project, user)
        settings = Attributes.read
        way = Attributes.value_key(project, :way, settings)
        phases = ::Project::Phase.where(project:, active: true).includes(:definition).sort_by { |p| LifeCycle.order_key(p) }.map do |phase|
          { name: phase.definition.name, start: phase.start_date, finish: phase.finish_date,
            gate: phase.definition.finish_gate ? phase.definition.finish_gate_name : nil }
        end
        work = ::WorkPackage.visible(user).where(project:).includes(:status, :type, :assigned_to).to_a
        milestones = work.select { |wp| wp.type&.is_milestone? || wp.type&.name == "Milestone" }.sort_by { |wp| wp.due_date || Date.new(9999) }
        members = ::Member.where(project:, entity_id: nil).includes(:principal, :roles).to_a
                          .select { |m| m.principal.is_a?(::User) }
                          .sort_by { |m| [m.roles.all? { |r| r.name == "Member" } ? 1 : 0, m.principal.name.to_s] }
        child_ids = ::Project.where(parent_id: project.id).pluck(:id)
        children = child_ids.empty? ? [] : ProjectRows.build(ProjectRows.load(user:, archived: false, all: true))[:rows].select { |row| child_ids.include?(row[:id]) }
        money = MoneyPages.allowed?(user, project) ? MoneyPages.finances(user, all: true)[:lines].to_h { |l| [l[:id], l] } : {}
        current = LifeCycle.current(phases)
        children = children.map { |row| row.merge(line: money[row[:id]], stage: stage(row[:id])) }
        logs = DecidePages.logs(project, user)[:lists].transform_values { |rows| rows.count { |r| !r[:wp].status&.is_closed } }
        {
          agifall: (AgifallPages.load(project, user) if Attributes.kind_of(project).to_s != "program" && way.to_s == "hybrid"), waterfall: (WaterfallPages.load(project, user) if Attributes.kind_of(project).to_s != "program" && WaysOfWorking.staged?(way)),
          line: money[project.id], logs:, registers: ::Planniq::RegisterItem.of(project), log_rows: log_rows(project, user), stage: current && phases.index(current).to_i + 1,
          way: way && WaysOfWorking.way(way), kind: Attributes.kind_of(project, settings), phases:,
          current: LifeCycle.current(phases), status: project.status_code, explanation: project.status_explanation,
          by_status: by_status(work.map { |wp| { status: wp.status&.name, closed: wp.status&.is_closed } }),
          open_count: work.count { |wp| !wp.status&.is_closed }, milestones: milestones.first(6), members: members.first(8),
          member_count: members.length, children:, activity: by_day(activity(project, user)),
          lead: (id = Attributes.lead_id(project, settings)) && ::User.find_by(id:)
        }
      end

      # The open lines of the logs, newest first, for the card on the overview.
      def self.log_rows(project, user)
        lists = DecidePages.logs(project, user)[:lists]
        rows = lists.flat_map { |key, list| list.map { |r| r.merge(key:) } }.reject { |r| r[:wp].status&.is_closed }
        rows.sort_by { |r| -r[:wp].id }.first(5)
      end

      # The phase or stage a project is in, for its row under its parent.
      def self.stage(id)
        phases = ::Project::Phase.where(project_id: id, active: true).includes(:definition).sort_by { |p| LifeCycle.order_key(p) }
                                 .map { |p| { name: p.definition.name, start: p.start_date, finish: p.finish_date } }
        LifeCycle.current(phases)&.fetch(:name)
      end

      # The latest changes of the project's work items, as { at:, kind:, user:, subject:, id: }.
      def self.activity(project, user)
        subjects = ::WorkPackage.visible(user).where(project:).pluck(:id, :subject).to_h
        ::Journal.where(journable_type: "WorkPackage", journable_id: subjects.keys).includes(:user).order(created_at: :desc).limit(ACTIVITY)
                 .map do |journal|
          { at: journal.created_at, kind: journal.version == 1 ? :created : :changed, user: journal.user&.name,
            subject: subjects[journal.journable_id], id: journal.journable_id }
        end
      end

      module ControllerCallbacks
        def self.included(base)
          base.before_action :planniq_overview, only: :show
        end

        private

        # The person's own widgets under the Overview, as on Home (change home): their layout and its data.
        def planniq_project_widgets
          @planniq_widget_layout = ProjectWidgets.layout_for(User.current, @project)
          @planniq_widget_data = ProjectWidgets.data(User.current, @project, @planniq_widget_layout.map { |w| w["key"] })
        rescue StandardError => e
          Rails.logger.error("[openproject-planniq] Project widgets: #{e.class}: #{e.message}")
          @planniq_widget_layout = []
          @planniq_widget_data = {}
        end

        def planniq_overview
          return unless request.format.html? && @project

          planniq_project_widgets

          # A Scrum team opens on its team page (change boards-backlogs-teams).
          if Attributes.kind_of(@project) == :scrum_team && defined?(AgilePages)
            @planniq_team = AgilePages.team(@project, User.current)
            return render("planniq/teams/show", layout: "base")
          end

          # A train opens on its own page (change trains-and-pi).
          if defined?(PiPages) && PiPages.train?(@project)
            @planniq_train = PiPages.train(@project, User.current)
            return render("planniq/trains/show", layout: "base")
          end

          # A portfolio opens on its own page (change portfolios).
          if @project.workspace_type.to_s == "portfolio" && defined?(PortfoliosPage)
            @planniq_portfolio = PortfoliosPage.portfolio(@project, User.current)
            @planniq_portfolio_streams = begin
              ValueStreams.portfolio_streams(User.current, @project)
            rescue StandardError => e
              Rails.logger.error("[openproject-planniq] Portfolio value streams: #{e.class}: #{e.message}")
              nil
            end
            @planniq_portfolio_trains = begin
              ValueStreams.portfolio_overview(User.current, @project)
            rescue StandardError => e
              Rails.logger.error("[openproject-planniq] Portfolio trains: #{e.class}: #{e.message}")
              nil
            end
            return render("planniq/portfolios/show", layout: "base")
          end

          # Every other project opens on the same Overview, phases or not, so each has its widgets (OpProjectOverview).
          @planniq_overview = ProjectOverview.load(@project, User.current)
          render "planniq/overviews/show", layout: "base"
        end
      end
    end
  end
end
