# frozen_string_literal: true

module OpenProject
  module Planniq
    # Boards and Backlogs of classic work (10 November 2026, ADR 0039): a program, project or subproject that runs a
    # classic way of working (Waterfall, PRINCE2, PM², PMBOK, PMflex) has no sprints. Its Boards is the stage board: the
    # work packages of one phase by the state the project manager and the team give them (Authorised, In progress,
    # Completed, Accepted). Its Backlogs is the work breakdown: a tree of deliverables and work packages with their
    # phase, owner and date. Risks, issues, decisions and changes stay in Logs.
    module ClassicWork
      LOG_TYPES = ["Risk", "Issue", "Decision", "Change request", "Retro action", "Impediment", "Goal", "Key result"].freeze
      STATES = %i[authorised in_progress completed accepted].freeze
      # The status a state sets: the first of these that exists.
      STATUS_FOR = { authorised: ["New"], in_progress: ["In progress", "In development"], completed: ["In review", "Developed", "Tested"],
                     accepted: ["Closed", "Done", "Approved"] }.freeze
      NOT_STARTED = ["New", "In specification", "Specified", "Confirmed", "To be scheduled", "Scheduled"].freeze
      COMPLETED = /review|testing|tested|developed|completed|resolved|approval/i
      PM2_PHASES = %w[Initiating Planning Executing Closing].freeze
      OTHER_PHASES = %w[Initiation Design Build Handover].freeze
      Phase = Struct.new(:name, :from, :to, keyword_init: true)
      LIMIT = 400

      class << self
        def classic?(project)
          return false unless project

          way = WaysOfWorking.way(Attributes.value_key(project, :way))
          kind = Attributes.kind_of(project).to_s
          way&.family == "Classic" && kind != "portfolio" && project.workspace_type.to_s != "portfolio"
        end

        def state_of(status)
          return :accepted if status&.is_closed?
          return :completed if status&.name.to_s.match?(COMPLETED)
          return :authorised if NOT_STARTED.include?(status&.name.to_s)

          :in_progress
        end

        def status_for(state) = statuses_for(state).first

        # Every status of a state, the usual ones first: the board takes the first the workflow allows.
        def statuses_for(state)
          state = state.to_sym
          named = STATUS_FOR.fetch(state, []).filter_map { |name| ::Status.find_by(name:) }
          named + ::Status.order(:position).to_a.select { |s| state_of(s) == state && !named.include?(s) }
        end

        # The project's phases with dates (OpenProject's project life cycle); without them the four phases of its way,
        # the third running now.
        def phases(project, today: Date.today)
          dated = ::Project::Phase.where(project:).active.where.not(start_date: nil).order(:start_date).to_a
          return dated.map { |p| Phase.new(name: p.name, from: p.start_date, to: p.finish_date || p.start_date) } if dated.any?

          names = WaysOfWorking.way(Attributes.value_key(project, :way))&.key == :pm2 ? PM2_PHASES : OTHER_PHASES
          bounds = [[Date.new(1900), today - 46], [today - 45, today - 1], [today, today + 60], [today + 61, Date.new(2999)]]
          names.each_with_index.map { |name, i| Phase.new(name:, from: bounds[i][0], to: bounds[i][1]) }
        end

        def phase_index(phases, date, today: Date.today)
          date ||= today
          return 0 if date < phases.first.from

          phases.index { |p| date <= p.to } || (phases.length - 1)
        end

        def load(project, user, today: Date.today)
          ph = phases(project, today:)
          scope = ::WorkPackage.visible(user).where(project_id: project.self_and_descendants.select(:id))
                               .joins(:type).where.not(types: { name: LOG_TYPES })
          items = scope.includes(:type, :status, :assigned_to, :project).order(:id).limit(LIMIT).to_a
          rows = items.map { |wp| { wp:, phase: phase_index(ph, wp.due_date, today:), state: state_of(wp.status) } }
          { phases: ph, current: phase_index(ph, today, today:), rows:, total: scope.count }
        end

        # The tree of the work breakdown: [{ code:, depth:, row: } or { code:, project: }], the project's own work first,
        # each child under its parent, then each project under it as a branch.
        def breakdown(project, rows)
          by_id = rows.index_by { |r| r[:wp].id }
          kids = rows.group_by { |r| by_id.key?(r[:wp].parent_id) ? r[:wp].parent_id : nil }
          out = []
          walk = lambda do |row, code, depth|
            out << { code:, depth:, row: }
            Array(kids[row[:wp].id]).sort_by { |r| r[:wp].id }.each_with_index { |c, i| walk.call(c, "#{code}.#{i + 1}", depth + 1) }
          end
          branch = lambda do |proj, prefix|
            tops = Array(kids[nil]).select { |r| r[:wp].project_id == proj.id }.sort_by { |r| r[:wp].id }
            out << { code: prefix, project: proj } unless proj == project
            tops.each_with_index { |r, i| walk.call(r, [prefix.presence, i + 1].compact.join("."), 0) }
            proj.children.active.order(:name).each_with_index { |sub, j| branch.call(sub, [prefix.presence, tops.length + j + 1].compact.join(".")) }
          end
          branch.call(project, "")
          out
        end
      end
    end
  end
end
