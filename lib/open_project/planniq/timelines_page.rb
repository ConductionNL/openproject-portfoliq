# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The global Timelines page (change timelines, ADRs 0030, 0037; OpTimelines, OpEcTimelines): the rows of Projects
    # on one scale with the tabs Roadmap, Gantt, Milestones and Capacity and scenarios, and the dependencies between
    # projects. The rows are ProjectRows' rows, so groups, IDs and hierarchy match Projects. The scale is Timeline's.
    # Needs Rails.
    module TimelinesPage
      ROW = 36

      class << self
        # within: a project; only it and the projects under it (a project's Roadmaps, 9 November 2026).
        def load(user:, tab:, offset:, scenario: nil, today: Date.today, within: nil)
          # The roadmap runs in weeks (OpTimelines); Gantt, Milestones and Capacity keep the months.
          # Both run to the end of next year; the page scrolls sideways (9 November 2026).
          through = Timeline.horizon(today)
          scale = tab.to_s == "roadmap" ? Timeline.weeks(today:, offset:, through:) : Timeline.scale(today:, offset:, through:)
          rows = ProjectRows.build(ProjectRows.load(user:, archived: false))[:rows]
          if within
            inside = [within.id] + within.descendants.pluck(:id)
            rows = rows.select { |row| inside.include?(row[:id]) }
          end
          ids = rows.map { |row| row[:id] }
          starts = ::WorkPackage.where(project_id: ids).where.not(start_date: nil).group(:project_id).minimum(:start_date)
          ends = ::WorkPackage.where(project_id: ids).where.not(due_date: nil).group(:project_id).maximum(:due_date)
          phases = phases_of(ids)
          shifts = scenario&.shifts || {}
          rows = rows.each_with_index.map do |row, index|
            finish = row[:finish_sort].present? ? Date.parse(row[:finish_sort].to_s) : ends[row[:id]]
            start = [starts[row[:id]], phases[row[:id]]&.map { |p| p[:start] }&.compact&.min].compact.min
            moved = shifts.to_h.transform_keys(&:to_s)[row[:id].to_s].to_i
            row.merge(index:, start:, finish:, moved:,
                      bar: Timeline.place(Timeline.shift(start, row[:id], shifts), Timeline.shift(finish, row[:id], shifts), scale),
                      phases: (phases[row[:id]] || []).filter_map { |p| (spot = Timeline.place(p[:start], p[:finish], scale)) && p.merge(spot:) })
          end
          data = { scale:, rows:, today: Timeline.spot(today, scale), tab:, offset: offset.to_i }
          data[:milestones] = milestones(user, ids, rows, scale, shifts) if %w[gantt milestones].include?(tab)
          data[:dependencies] = dependencies(user, ids, rows, scale) if tab == "gantt"
          data[:frames] = frames(rows, scale) if tab == "roadmap"
          data[:items] = work_items(user, ids, scale) if %w[roadmap gantt].include?(tab)
          data[:capacity] = capacity(rows, scale) if tab == "capacity"
          data
        end

        private

        # The open work items of each project, top down (9 November 2026): { project_id => [{ id:, key:, subject:,
        # type:, depth:, parent_id:, kids:, closed:, spot:, milestone: }] } in tree order, a child under its parent
        # when that parent is in the same project. Without a start a bar starts the usual length of its type earlier.
        LENGTH = { "Epic" => 42, "Capability" => 35, "Feature" => 14, "User story" => 7, "Task" => 4, "Bug" => 3, "Deliverable" => 21 }.freeze
        LEFT_OUT = ["Retro action", "Impediment", "Service request", "Sprint change"].freeze

        def work_items(user, ids, scale)
          records = ::WorkPackage.visible(user).where(project_id: ids).joins(:status).where(statuses: { is_closed: false })
                                 .includes(:type).order(:id).limit(1500).to_a
                                 .reject { |wp| LEFT_OUT.include?(wp.type&.name) }
          records.group_by(&:project_id).transform_values do |list|
            here = list.index_by(&:id)
            kids = list.group_by(&:parent_id)
            out = []
            walk = lambda do |wp, depth, anc|
              finish = wp.due_date || wp.start_date
              start = wp.start_date || (finish && (finish - LENGTH.fetch(wp.type&.name, 0)))
              out << { id: wp.id, key: ItemKeys.of(wp), subject: wp.subject, type: wp.type&.name, depth:, anc:, parent_id: (wp.parent_id if here[wp.parent_id]),
                       kids: (kids[wp.id] || []).any?, milestone: wp.type&.name == "Milestone" || (start == finish && !LENGTH.key?(wp.type&.name)),
                       spot: Timeline.place(start, finish, scale), point: finish && Timeline.spot(finish, scale),
                       # dates outside the scale: before it or after it, not "no dates"
                       outside: (finish && finish < scale[:from] ? :before : (start && start > scale[:to] ? :after : nil)), finish: }
              (kids[wp.id] || []).each { |child| walk.call(child, depth + 1, anc + [wp.id]) }
            end
            list.reject { |wp| here[wp.parent_id] }.each { |wp| walk.call(wp, 0, []) }
            out
          end
        end

        # Moves the dates of the open work items by the scenario and removes the scenario: how many moved.
        public def apply!(scenario, user)
          moved = 0
          ::WorkPackage.transaction do
            scenario.shifts.each do |project_id, days|
              project = ::Project.visible(user).find_by(id: project_id)
              next unless project && days.to_i != 0 && user.allowed_in_project?(:edit_work_packages, project)

              ::WorkPackage.where(project:).joins(:status).where(statuses: { is_closed: false }).where.not(due_date: nil).find_each do |wp|
                wp.update_columns(due_date: wp.due_date + days.to_i, start_date: wp.start_date && (wp.start_date + days.to_i), updated_at: Time.current)
                moved += 1
              end
            end
            scenario.destroy
          end
          moved
        end

        def phases_of(ids)
          return {} unless defined?(::Project::Phase)

          ::Project::Phase.where(project_id: ids, active: true).includes(:definition).to_a.group_by(&:project_id).transform_values do |list|
            list.sort_by { |p| LifeCycle.order_key(p) }.map { |p| { name: p.definition.name, start: p.start_date, finish: p.finish_date } }
          end
        end

        def milestones(user, ids, rows, scale, shifts)
          by_id = rows.index_by { |row| row[:id] }
          ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { is_milestone: true }).where.not(due_date: nil)
                       .includes(:project, :status).order(:due_date).to_a.map do |wp|
            due = Timeline.shift(wp.due_date, wp.project_id, shifts)
            row = by_id[wp.project_id]
            { id: wp.id, subject: wp.subject, due:, original: wp.due_date, project_id: wp.project_id, project: wp.project&.name,
              portfolio: row && row[:group], status: wp.status&.name, closed: wp.status&.is_closed,
              description: wp.description.to_s.gsub(/<[^>]+>|[*_#>`]/, "").strip.truncate(160),
              spot: Timeline.spot(due, scale), row: row && row[:index] }
          end
        end

        # Follows relations whose work items sit in different projects: [{ from:, to:, late:, x1:, y1:, x2:, y2: }].
        def dependencies(user, ids, rows, scale)
          index = rows.to_h { |row| [row[:id], row[:index]] }
          visible = ::WorkPackage.visible(user).where(project_id: ids)
          ::Relation.where(relation_type: "follows", from_id: visible.select(:id), to_id: visible.select(:id))
                    .includes(:from, :to).to_a.filter_map do |relation|
            successor = relation.from
            predecessor = relation.to
            next if successor.project_id == predecessor.project_id

            finish = predecessor.due_date || predecessor.start_date
            start = successor.start_date || successor.due_date
            { from: predecessor, to: successor, late: Timeline.late?(finish, start),
              x1: Timeline.spot(finish, scale), x2: Timeline.spot(start, scale),
              y1: index[predecessor.project_id], y2: index[successor.project_id] }
          end
        end

        # The frame of each row's way of working: phases for classic projects, versions for agile ones, sprints for
        # teams. { project_id => [{ name:, spot: }] }
        def frames(rows, scale)
          ids = rows.map { |row| row[:id] }
          versions = ::Version.where(project_id: ids).where.not(effective_date: nil).to_a.group_by(&:project_id)
          sprints = defined?(::Sprint) ? ::Sprint.where(project_id: ids).to_a.group_by(&:project_id) : {}
          rows.to_h do |row|
            list = if %i[scrum_team kanban_team].include?(row[:kind])
                     (sprints[row[:id]] || []).map { |s| { name: s.name.sub("Sprint ", "S"), start: s.start_date, finish: s.finish_date, kind: :sprint } }
                   elsif row[:phases].any?
                     row[:phases].map { |p| p.slice(:name, :start, :finish).merge(kind: :phase) }
                   else
                     (versions[row[:id]] || []).map { |v| { name: v.name, start: v.start_date || v.effective_date, finish: v.effective_date, kind: :release } }
                   end
            [row[:id], list.filter_map { |f| (spot = Timeline.place(f[:start], f[:finish], scale)) && f.merge(spot:) }]
          end
        end

        # Planned points against capacity per sprint of every team on the scale.
        def capacity(rows, scale)
          teams = rows.select { |row| row[:kind] == :scrum_team }
          return [] if teams.empty? || !defined?(::Sprint)

          sprints = ::Sprint.where(project_id: teams.map { |row| row[:id] }).where.not(start_date: nil).to_a
          notes = ::Planniq::SprintNote.where(sprint_id: sprints.map(&:id)).index_by(&:sprint_id)
          points = ::WorkPackage.where(sprint_id: sprints.map(&:id)).group(:sprint_id).sum(:story_points)
          teams.map do |row|
            list = sprints.select { |s| s.project_id == row[:id] }.sort_by(&:start_date).filter_map do |s|
              spot = Timeline.place(s.start_date, s.finish_date, scale)
              spot && { name: s.name, spot:, **Timeline.load(points[s.id], notes[s.id]&.capacity) }
            end
            { row:, sprints: list }
          end
        end
      end
    end
  end
end
