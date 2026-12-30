# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The pages of boards, backlogs, sprints and team (change boards-backlogs-teams, ADR 0027), on OpenProject's own
    # data: Rails callbacks on its Boards, Backlog and All sprints pages render planniq's pages, and a Scrum team's
    # overview becomes its team page. ?classic=1 keeps OpenProject's own page; its boards, sprint dialogs and task
    # boards stay where they are. The rules are in Agile; this module loads and installs. Needs Rails.
    module AgilePages
      CARD_LIMIT = 600
      READY = "Ready"

      class << self
        def install!
          install(::Boards::BoardsController, BoardsCallbacks, :index) if defined?(::Boards::BoardsController)
          install(::Backlogs::BacklogController, BacklogCallbacks, :show) if defined?(::Backlogs::BacklogController)
          install(::Backlogs::SprintsController, SprintsCallbacks, :index) if defined?(::Backlogs::SprintsController)
        end

        # The Ready attribute of work items and the WIP limits, made when missing. Safe to run again.
        def seed!
          settings = Attributes.read
          field = ::WorkPackageCustomField.find_by(id: settings["ready_field"]) ||
                  ::WorkPackageCustomField.find_by(name: READY, field_format: "bool") ||
                  ::WorkPackageCustomField.create!(name: READY, field_format: "bool", is_for_all: true, is_required: false,
                                                   is_filter: true, default_value: "0")
          field.type_variants = ::TypeVariant.all.to_a if field.type_variants.empty?
          settings["ready_field"] = field.id
          settings["wip_limits"] ||= Agile::DEFAULT_LIMITS
          Setting.plugin_openproject_planniq = settings
          settings
        end

        def wip_limits(settings = Attributes.read) = (settings["wip_limits"] || Agile::DEFAULT_LIMITS).transform_values(&:to_i)

        def ready_field(settings = Attributes.read) = ::WorkPackageCustomField.find_by(id: settings["ready_field"])

        # The open work items a person can see, of one project or of all, as Agile::Card.
        def cards(user:, project: nil)
          scope = ::WorkPackage.visible(user).joins(:status).where(statuses: { is_closed: false })
          # The global board builder takes every type (11 November 2026): its Filter narrows them.
          scope = project ? scope.where(project:) : scope
          records = scope.includes(:type, :status, :assigned_to, :project, :sprint, :priority).order(updated_at: :desc).limit(CARD_LIMIT).to_a
          info = project_info(records.map(&:project_id).uniq)
          teams = teams_of_people(records.filter_map(&:assigned_to_id).uniq)
          pis = program_increments
          records.map do |wp|
            p = info[wp.project_id] || {}
            Agile::Card.new(id: wp.id, subject: wp.subject, type: wp.type&.name, status: wp.status&.name, closed: false,
                            project_id: wp.project_id, project_name: wp.project&.name, portfolio: p[:portfolio],
                            team: p[:team] ? wp.project.name : teams[wp.assigned_to_id], assignee_id: wp.assigned_to_id,
                            assignee_name: wp.assigned_to&.name, due: wp.due_date, points: wp.try(:story_points),
                            train: p[:train], version: wp.try(:sprint)&.name, priority: wp.priority&.name,
                            pi: pi_of(pis, wp.try(:sprint)&.start_date || wp.due_date))
          end
        end

        # The Projects board (10 November 2026, ADR 0039): every program, project and subproject you can see, with its
        # status, its portfolio (for the swimlane), its way of working and its open work items.
        PROJECT_STATUSES = %i[not_started on_track at_risk off_track finished].freeze
        def project_statuses = PROJECT_STATUSES

        def projects_board(user, all_kinds: false)
          settings = Attributes.read
          all = ::Project.visible(user).active.to_a
          kinds = all.to_h { |p| [p.id, Attributes.kind_of(p, settings).to_s] }
          by_id = all.index_by(&:id)
          open = ::WorkPackage.visible(user).joins(:status).where(statuses: { is_closed: false }).group(:project_id).count
          # The board builder (all: true) takes every project, portfolios, trains and teams too; its Filter narrows them.
          all.select { |p| all_kinds || (%w[program project subproject simple_project].include?(kinds[p.id]) && p.workspace_type.to_s != "portfolio") }.map do |p|
            up = p.parent_id && by_id[p.parent_id]
            up = up.parent_id && by_id[up.parent_id] while up && kinds[up.id] != "portfolio" && up.workspace_type.to_s != "portfolio"
            status = p.status_code.to_s.presence&.to_sym
            status = :not_started unless PROJECT_STATUSES.include?(status)
            { project: p, kind: kinds[p.id], status:, portfolio: up&.name, way: (key = Attributes.value_key(p, :way, settings)).present? ? WaysOfWorking.way(key)&.label : nil,
              open: p.self_and_descendants.pluck(:id).sum { |id| open[id].to_i } }
          end.sort_by { |r| r[:project].name }
        end

        # The board the page opens on: all your work items by status, a swimlane per project, no filter.
        MainBoard = Struct.new(:scope, :columns_by, :lanes, :filters, :cards, :row_style, :dependencies)
        MAIN_BOARD = MainBoard.new("all", "status", "project", {}, "items", "side", false).freeze
        # New board (11 November 2026): no columns yet, built from scratch.
        NEW_BOARD = MainBoard.new("all", nil, "none", {}, "items", "side", false).freeze
        def main_board = MAIN_BOARD

        # The cards (work items or project rows) without the columns and rows that are hidden.
        def unhidden(list, setup)
          return list if setup[:hide_cols].empty? && setup[:hide_rows].empty?

          list.reject do |c|
            (setup[:by] && setup[:hide_cols].include?(BoardFields.value(c, setup[:by]))) ||
              (setup[:lanes] != "none" && setup[:hide_rows].include?(BoardFields.value(c, setup[:lanes])))
          end
        end

        # The cards of a shared board that its owner sees and you do not (11 November 2026): their type and status
        # stay, everything that would tell what or whose they are becomes "No access".
        def locked_cards(board, setup, yours)
          owner = board.user
          theirs = ::User.execute_as(owner) { scoped(cards(user: owner), setup[:scope], owner) }
          na = I18n.t("planniq.agile.share.no_access")
          theirs.reject { |c| yours.include?(c.id) }.map do |c|
            Agile::Card.new(id: nil, subject: na, type: c.type, status: c.status, closed: false, project_id: nil, project_name: na,
                            portfolio: na, team: na, train: na, assignee_id: nil, assignee_name: na, due: c.due,
                            version: c.version, priority: c.priority, locked: true)
          end
        end

        # Sharing of your own saved board (11 November 2026): the people it is shared with, how many of its cards each
        # may see, and the people you may add.
        # members: [[user, role]]. A default board has the same, from its shares (12 November 2026).
        def share_info(owner, members, cards)
          ids = cards.reject(&:locked).map(&:id)
          members = members.select { |u, _| u&.active? }
          sees = members.to_h { |u, _| [u.id, ::WorkPackage.visible(u).where(id: ids).count] }
          taken = members.map { |u, _| u.id } + [owner.id]
          people = ::User.active.where(type: "User").where.not(id: taken).order(:firstname, :lastname).limit(500).map { |u| { id: u.id, name: u.name } }
          { owner:, members:, sees:, total: ids.size, people: }
        end

        # Program increments by name with their first and last day, over all trains (12 November 2026).
        def program_increments
          ::Planniq::ProgramIncrement.all.group_by(&:name).map { |name, list| [name, list.map(&:start_date).min, list.map(&:end_date).max] }.sort_by { |_, from, _| from }
        rescue StandardError
          []
        end

        # The PI a day falls in; after the last one Later.
        def pi_of(pis, date)
          return nil if date.nil? || pis.empty?

          hit = pis.find { |_, from, to| date >= from && date <= to }
          return hit[0] if hit

          date > pis.last[2] ? I18n.t("planniq.agile.saved.later_pi") : nil
        end

        # The kind of a dependency, for its colour (12 November 2026): needs blue, blocked by red, follows purple.
        DEP_KIND = { "requires" => "needs", "required" => "needs", "blocks" => "blocked", "follows" => "follows", "precedes" => "follows" }.freeze

        # What waits on what among these work items, from OpenProject's relations: [waiting id, delivering id].
        def dependency_pairs(ids)
          return [] if ids.empty?

          # Needs (requires) waits too (12 November 2026): what the work item needs comes first.
          ::Relation.where(from_id: ids, to_id: ids).where(relation_type: %w[follows precedes blocks requires required]).pluck(:from_id, :to_id, :relation_type)
                    .map { |from, to, type| (%w[follows requires].include?(type) ? [from, to] : [to, from]) + [DEP_KIND[type]] }.uniq { |p| p.first(2) }
        rescue StandardError
          []
        end
        def new_board = NEW_BOARD

        # The boards of the Saved menu as starting points: Projects (projects by status, a row per portfolio), Program
        # (features by sprint, a row per team), Portfolio (epics and capabilities by status, a row per portfolio).
        def board_preset(tab, cards)
          types = cards.map(&:type).compact.uniq
          key = defined?(OpenProject::Thematiq::Components) ? OpenProject::Thematiq::Components.key(I18n.t("planniq.agile.saved.fields.type")) : "type"
          case tab
          when "new" then NEW_BOARD
          when "projects" then MainBoard.new("all", "pstatus", "portfolio", {}, "projects", "side", false)
          when "program" then MainBoard.new("all", "version", "team", { key => types - %w[Feature Milestone] }, "items", "side", true)
          when "portfolio" then MainBoard.new("all", "status", "portfolio", { key => types - %w[Epic Capability] }, "items", "side", false)
          else MAIN_BOARD
          end
        end

        # A saved board's settings, with what the address changes on the board (not saved until Save).
        def saved_setup(board, params)
          scope = params[:scope].to_s.match?(/\A(all|mine|p\d+)\z/) ? params[:scope].to_s : board.scope
          cards = BoardFields::CARDS.include?(params[:cards].to_s) ? params[:cards].to_s : (board.cards.presence || "items")
          base_by = board.columns_by if BoardFields.valid?(cards, board.columns_by)
          by = BoardFields.valid?(cards, params[:columns_by]) ? params[:columns_by].to_s : base_by
          base_lanes = BoardFields.valid?(cards, board.lanes) ? board.lanes : "none"
          lanes = params[:lanes].to_s == "none" || BoardFields.valid?(cards, params[:lanes]) ? params[:lanes].to_s : base_lanes
          # Rows as bars on top or a column on the side, and the dependencies on or off (11 November 2026).
          row_style = %w[bar side].include?(params[:row_style].to_s) ? params[:row_style].to_s : (board.row_style.presence || "side")
          deps = params.key?(:deps) ? params[:deps].to_s == "1" : !!board.dependencies
          # Hidden columns and rows (11 November 2026): kept in the saved board's filters under __columns and __rows.
          stored = board.filters.to_h
          hide = ->(param, slot) { params.key?(param) ? params[param].to_s.split("|").compact_blank : Array(stored[slot]) }
          hide_cols = hide.(:hide_cols, "__columns")
          hide_rows = hide.(:hide_rows, "__rows")
          { scope:, kind: cards, by:, lanes:, row_style:, deps:, hide_cols:, hide_rows:, filters: stored.except("__columns", "__rows"),
            changed: [scope, cards, by, lanes, row_style, deps] != [board.scope, board.cards.presence || "items", board.columns_by, board.lanes, board.row_style.presence || "side", !!board.dependencies] }
        end

        # The cards of a board's scope: all, the person's own, or a portfolio, program or train with what is under it.
        def scoped(cards, scope, user)
          case scope
          when "mine" then cards.select { |c| c.assignee_id == user.id }
          when /\Ap(\d+)\z/
            root = ::Project.visible(user).find_by(id: Regexp.last_match(1))
            ids = root ? root.self_and_descendants.pluck(:id) : []
            cards.select { |c| ids.include?(c.project_id) }
          else cards
          end
        end

        # What a saved board can hold: all projects, your work, and every portfolio, program and train you can see.
        def board_scopes
          settings = Attributes.read
          kinds = %w[portfolio program release_train solution_train]
          picks = ::Project.visible.active.order(:name).select { |p| kinds.include?(Attributes.kind_of(p, settings).to_s) || p.workspace_type.to_s == "portfolio" }
          [["all", nil], ["mine", nil]] + picks.map { |p| ["p#{p.id}", p.name] }
        end

        # OpBoards' columns first, then whatever else an instance has, in its own order.
        BOARD_ORDER = ["New", "In development", "In review", "On hold", "Needs clarification"].freeze

        def status_order
          names = ::Status.order(:position).pluck(:name)
          (BOARD_ORDER & names) + (names - BOARD_ORDER)
        end

        def status_ids = ::Status.pluck(:name, :id).to_h

        # Everything the backlog page shows: the sprints that are not completed, each with its items, points,
        # capacity and goal, and the ranked product backlog.
        def backlog(project, user)
          ready = ready_values(project)
          sprints = ::Sprint.for_project(project).not_completed.order_by_date.to_a
          {
            sprints: sprints.map { |sprint| sprint_view(sprint, project, ready) },
            backlog: backlog_items(project, user, ready), ready_field: ready_field, refinement: event_meetings(project)[:refinement]
          }
        end

        def backlog_items(project, user, ready = ready_values(project), limit: nil)
          scope = ::WorkPackage.visible(user).where(project:, sprint_id: nil).joins(:status).where(statuses: { is_closed: false })
                               .includes(:type, :status, :assigned_to, :parent, :category).order_by_position.order(:id)
          scope = scope.limit(limit) if limit
          scope.to_a.each_with_index.map { |wp, i| item(wp, ready, rank: i + 1) }
        end

        # Every sprint of a project, newest first, with planned and done points, goal, goal met, carry-over and the
        # retrospective action, and the average velocity of the last four completed.
        # The next meeting of each sprint event of a team: { review: meeting, ... }.
        def event_meetings(project)
          ::Meeting.where(project:).not_templated.where(start_time: Time.current.beginning_of_day..).order(:start_time).to_a
                   .group_by { |meeting| Agile.event_of(meeting.title) }.except(nil).transform_values(&:first)
        end

        # The innovation and planning sprint of the team's train, from its PI: { name:, start:, finish: } or nil.
        def ip_sprint(project)
          train = project.ancestors.to_a.reverse.find { |a| PiPages.train?(a) } or return
          pi = ::Planniq::ProgramIncrement.current_for(train) or return
          ip = pi.iteration_list.find { |it| it[:ip] } or return
          ip.slice(:start, :finish).merge(pi: pi.name)
        end

        # The projects a team delivers for, from its attribute: names separated by commas, each a project or plain text.
        def delivers_for(project)
          Attributes.stored(project, :delivers_for).to_s.split(",").map(&:strip).compact_blank.map do |name|
            { name:, project: ::Project.visible.find_by(name:) }
          end
        end

        def sprints(project)
          list = ::Sprint.for_project(project).order_by_date.to_a.reverse
          notes = ::Planniq::SprintNote.where(sprint_id: list.map(&:id)).index_by(&:sprint_id)
          items = ::WorkPackage.where(project:, sprint_id: list.map(&:id)).includes(:status).group_by(&:sprint_id)
          rows = list.map do |sprint|
            points = Agile.sprint_points((items[sprint.id] || []).map { |wp| { points: wp.story_points, closed: wp.status&.is_closed } })
            note = notes[sprint.id]
            { sprint:, goal: sprint.goal_text_for(project), note:, capacity: note&.capacity, goal_met: note&.goal_met, goal_state: Agile.goal_state(note&.goal_met, note&.goal_partly),
              retro_action: note&.retro_action, feedback_items: note&.feedback_items, stakeholders: note&.stakeholders, count: (items[sprint.id] || []).length, **points }
          end
          done = rows.select { |row| row[:sprint].completed? }.reverse.map { |row| row[:done] }
          { rows:, velocity: Agile.velocity(done), current: rows.find { |row| row[:sprint].active? }, ip: ip_sprint(project), meetings: event_meetings(project) }
        end

        # The team page of a Scrum team: the running sprint with its day, points, burndown and items, the team
        # backlog, members with their hours, velocity, impediments and the coming events.
        def team(project, user)
          ready = ready_values(project)
          all = sprints(project)
          current = all[:current]&.dig(:sprint) || ::Sprint.for_project(project).not_completed.order_by_date.first
          view = current && sprint_view(current, project, ready)
          previous = all[:rows].find { |row| row[:sprint].completed? }&.dig(:sprint)
          following = ::Sprint.for_project(project).in_planning.order_by_date.to_a.find { |s| s.id != current&.id }
          {
            sprint: view, burndown: current && burn(current, project), previous: previous && burn(previous, project),
            backlog: backlog_items(project, user, ready, limit: 8), members: members(project, current), delivers_for: delivers_for(project),
            velocity: all[:rows].select { |row| row[:sprint].completed? }.first(4).reverse,
            average: all[:velocity],
            impediments: ::WorkPackage.visible(user).where(project:).joins(:status).where(statuses: { name: Agile::ON_HOLD, is_closed: false }).to_a,
            events: current ? Agile.events(sprint_finish: current.finish_date, next_start: following&.start_date) : []
          }
        end

        # { left: [[day, points]], ideal: [[day, points]], total: } of a sprint, from when its items were closed.
        def burn(sprint, project)
          wps = sprint.work_packages_for(project).includes(:status).to_a
          closed_on = closed_dates(wps.select { |wp| wp.status&.is_closed }.map(&:id))
          items = wps.map { |wp| { points: wp.story_points.to_i, closed_on: closed_on[wp.id] } }
          total = items.sum { |i| i[:points] }
          { total:, left: Agile.burndown(items, start: sprint.start_date, finish: sprint.finish_date),
            ideal: Agile.ideal(total, start: sprint.start_date, finish: sprint.finish_date),
            days: Agile.working_days(sprint.start_date, sprint.finish_date) }
        end

        private

        def install(controller, callbacks, action)
          return if controller.include?(callbacks)

          controller.include(callbacks)
          controller.helper(::Planniq::AgileHelper)
          callbacks.attach(controller, action)
        end

        # Who of the project is away in a sprint: [[name, working days]]; nil for a sprint that is over.
        def away(project, sprint)
          return if sprint.completed?

          users = ::Member.where(project:, entity_id: nil).pluck(:user_id)
          ::Planniq::TimeOff.where(user_id: users).where(from_date: ..sprint.finish_date, to_date: sprint.start_date..).includes(:user).to_a
                            .group_by(&:user).filter_map do |user, off|
            days = off.sum { |o| Agile.days_away(o.from_date, o.to_date, sprint.start_date, sprint.finish_date) }
            [user.firstname, days] if days.positive?
          end
        end

        def sprint_view(sprint, project, ready)
          wps = sprint.work_packages_for(project).includes(:type, :status, :assigned_to, :parent, :category).to_a
          note = ::Planniq::SprintNote.find_by(sprint_id: sprint.id)
          points = Agile.sprint_points(wps.map { |wp| { points: wp.story_points, closed: wp.status&.is_closed } })
          day, of = Agile.sprint_day(sprint.start_date, sprint.finish_date)
          { sprint:, goal: sprint.goal_text_for(project), capacity: note&.capacity, note:, day:, of:,
            load: Agile.load_state(points[:planned], note&.capacity), items: wps.map { |wp| item(wp, ready) }, away: away(project, sprint), **points }
        end

        def item(wp, ready, rank: nil)
          { wp:, id: wp.id, rank:, subject: wp.subject, type: wp.type&.name, status: wp.status&.name, closed: wp.status&.is_closed, value: wp.priority&.name,
            assignee: wp.assigned_to, parent: wp.parent&.subject, points: wp.story_points, ready: ready[wp.id], label: wp.category&.name,
            criteria: wp.description.to_s.scan(/^\s*[-*] /).length }
        end

        # { work_package_id => true } for the items marked Ready.
        public def ready_values(project)
          field = ready_field
          return {} unless field

          ::CustomValue.where(customized_type: "WorkPackage", custom_field_id: field.id, value: %w[1 t true])
                       .where(customized_id: ::WorkPackage.where(project:).select(:id)).pluck(:customized_id).to_h { |id| [id, true] }
        end

        # { work_package_id => date } of the first journal in which each was in a closed status.
        public def closed_dates(ids)
          return {} if ids.empty?

          closed = ::Status.where(is_closed: true).ids
          ::Journal.where(journable_type: "WorkPackage", journable_id: ids, data_type: "Journal::WorkPackageJournal")
                   .joins("JOIN work_package_journals wpj ON wpj.id = journals.data_id").where(wpj: { status_id: closed })
                   .group(:journable_id).minimum(:created_at).transform_values(&:to_date)
        end

        def members(project, sprint)
          hours = if sprint&.start_date && sprint.finish_date
                    ::TimeEntry.where(project:, spent_on: sprint.start_date..sprint.finish_date).group(:user_id).sum(:hours)
                  else
                    {}
                  end
          ::Member.where(project:, entity_id: nil).includes(:principal, :roles).to_a.select { |m| m.principal.is_a?(::User) }
                  .map { |m| { user: m.principal, roles: m.roles.map(&:name), hours: hours[m.principal.id].to_f.round } }
                  .tap { |rows| homes = PeoplePage.homes(rows.map { |m| m[:user] }); rows.each { |m| m[:home] = homes[m[:user].id] } }
                  .sort_by { |m| [-m[:hours], m[:user].name.to_s] }
        end

        # { project_id => { portfolio:, team: } }: its portfolio and whether it is a Scrum or Kanban team.
        def project_info(ids)
          return {} if ids.empty?

          values = ProjectRows.attribute_values(ids, Attributes.read)
          portfolios = ::Project.where(workspace_type: "portfolio").to_a
          ::Project.where(id: ids).to_a.to_h do |project|
            portfolio = portfolios.find { |p| p.lft < project.lft && p.rgt > project.rgt }
            train = project.self_and_ancestors.to_a.reverse.find { |a| Attributes.kind_of(a).to_s == "release_train" }
            [project.id, { portfolio: portfolio&.name, team: %i[scrum_team].include?(values.dig(project.id, :level)), train: train&.name }]
          end
        end

        # { user_id => team name }: the first team a person is a member of, for cards of projects that are no team,
        # and for People (change people-and-account).
        public def teams_of_people(user_ids)
          return {} if user_ids.empty?

          values = ProjectRows.attribute_values(::Project.active.ids, Attributes.read)
          team_ids = values.select { |_, v| %i[scrum_team].include?(v[:level]) }.keys
          names = ::Project.where(id: team_ids).pluck(:id, :name).to_h
          ::Member.where(project_id: team_ids, user_id: user_ids).order(:project_id).pluck(:user_id, :project_id)
                  .each_with_object({}) { |(user, project), out| out[user] ||= names[project] }
        end
      end

      # The global Boards page (tabs All projects, My work, All boards, Program board) and a project's status board.
      module BoardsCallbacks
        def self.attach(controller, action) = controller.before_action(:planniq_boards, only: action)

        private

        def planniq_boards
          return if params[:classic].present? || !request.format.html?
          # Classic work (10 November 2026): the stage board of its work packages.
          return planniq_stage_board if @project && ClassicWork.classic?(@project)

          saved = @project ? [] : ::Planniq::SavedBoard.visible_to(User.current).to_a
          # Projects board first, then the Work items board (all); My work is gone (10 November 2026, ADR 0039).
          # One board (10 November 2026, ADR 0039): the page opens on the board of your work items (all); the Board menu opens
          # the Projects, Program and Portfolio boards, the boards of your projects (boards) and the saved ones (b<id>).
          tab = %w[projects all boards program portfolio].include?(params[:tab].to_s) ? params[:tab].to_s : "all"
          # A board you built and saved (10 November 2026): its own tab, b<id>; the address may change its settings.
          board = saved.find { |sb| sb.tab == params[:tab].to_s }
          setup = nil
          tab = board.tab if board
          lanes = Agile::LANES.include?(params[:lanes].to_s) ? params[:lanes].to_s : (@project ? "assignee" : "project")
          filter = Agile::FILTERS.include?(params[:filter].to_s) ? params[:filter].to_s : nil
          cards = AgilePages.cards(user: User.current, project: @project)
          tab = "new" if params[:tab].to_s == "new" && !@project
          # Every board in the Saved menu is a starting point of the builder (11 November 2026): the controls stay on each.
          if board || (%w[all new projects program portfolio boards].include?(tab) && !@project)
            setup = AgilePages.saved_setup(board || AgilePages.board_preset(tab, cards), params)
            lanes = setup[:lanes]
            setup[:cards] = AgilePages.scoped(cards, setup[:scope], User.current)
            setup[:cards] = AgilePages.unhidden(setup[:cards], setup)
            setup[:pairs] = AgilePages.dependency_pairs(setup[:cards].map(&:id))
            # A board shared with you (11 November 2026): its cards in projects you may not see show grey.
            if board && !board.own?(User.current) && setup[:kind] == "items"
              setup[:cards] += AgilePages.unhidden(AgilePages.locked_cards(board, setup, cards.to_set(&:id)), setup)
            end
            if board&.own?(User.current)
              setup[:share] = AgilePages.share_info(board.user, board.members.includes(:user).map { |m| [m.user, m.role] }, setup[:cards])
            elsif !board && tab != "new"
              # A default board is shared as it is now: its tab and its address (12 November 2026).
              query = request.query_parameters.except("share", "tab").sort.to_h.to_query
              shares = ::Planniq::BoardShare.where(from_user_id: User.current.id, tab:, query:).includes(:user).to_a
              setup[:share] = AgilePages.share_info(User.current, shares.map { |s| [s.user, s.role] }, setup[:cards]).merge(live: { tab:, query: })
            end
          end
          pf = tab == "portfolio" && !@project ? PortfoliosPage.load(user: User.current, tab: "kanban", view: params[:view].presence) : nil
          @planniq_board = { tab:, lanes:, filter:, all: cards, statuses: AgilePages.status_order, status_ids: AgilePages.status_ids,
                             limits: AgilePages.wip_limits, boards: board_grids, trains: board_trains,
                             # The portfolio board, as on Portfolios (9 November 2026).
                             portfolio: pf&.dig(:kanban), portfolio_lanes: pf&.dig(:kanban_lanes),
                             saved:, board:, setup:, scopes: (@project ? [] : AgilePages.board_scopes),
                             projects: (@project ? [] : AgilePages.projects_board(User.current)),
                             project_rows: (setup && setup[:kind] == "projects" ? AgilePages.unhidden(AgilePages.projects_board(User.current, all_kinds: true), setup) : nil) }
          render(@project ? "planniq/boards/project" : "planniq/boards/index", layout: "base")
        end

        def planniq_stage_board
          @planniq_classic = ClassicWork.load(@project, User.current)
          phase = params[:phase].to_s.match?(/\A\d+\z/) ? params[:phase].to_i : @planniq_classic[:current]
          @planniq_classic[:phase] = phase.clamp(0, @planniq_classic[:phases].length - 1)
          render "planniq/boards/stage", layout: "base"
        end

        def board_trains
          return [] if @project

          settings = Attributes.read
          ::Project.visible.active.select { |p| Attributes.kind_of(p, settings).to_s == "release_train" }.sort_by(&:name)
        end

        def board_grids
          scope = ::Boards::Grid.includes(:project)
          scope = @project ? scope.where(project: @project) : scope.where(project: ::Project.visible.allowed_to(User.current, :show_board_views))
          scope.order(:name).to_a
        rescue StandardError
          []
        end
      end

      # A team's backlog: its sprints that are not completed and the ranked product backlog.
      module BacklogCallbacks
        def self.attach(controller, action) = controller.before_action(:planniq_backlog, only: action)

        private

        def planniq_backlog
          return if params[:classic].present? || turbo_frame_request? || !request.format.html?

          # Classic work (10 November 2026): the work breakdown of its deliverables and work packages.
          if ClassicWork.classic?(@project)
            @planniq_classic = ClassicWork.load(@project, User.current)
            @planniq_classic[:tree] = ClassicWork.breakdown(@project, @planniq_classic[:rows])
            return render("planniq/backlogs/breakdown", layout: "base")
          end

          @planniq_backlog = AgilePages.backlog(@project, User.current)
          render "planniq/backlogs/show", layout: "base"
        end
      end

      # All sprints of a team: goal, goal met, carry-over and the retrospective action, sprint by sprint.
      module SprintsCallbacks
        def self.attach(controller, action)
          controller.before_action(:planniq_sprints, only: action)
          # The Retrospectives tab is the menu's Retrospectives (16 November 2026); the other tabs stay Sprints.
          controller.current_menu_item(action) { |c| c.params[:tab] == "retros" ? :planniq_retros : :all_sprints }
        end

        private

        def planniq_sprints
          return if params[:classic].present? || turbo_frame_request? || !request.format.html?

          @planniq_sprints = AgilePages.sprints(@project)
          render "planniq/sprints/index", layout: "base"
        end
      end
    end
  end
end
