# frozen_string_literal: true

require "date"
require "set"

module OpenProject
  module Planniq
    # The rows of the global Work items list as the twin's OpAllWorkItems draws it (change work-items, ADR 0026):
    # grouped by project in the order of Projects, each child one step in under its parent, with the type, status,
    # assignee, priority and due date of each, and the standard views.
    #
    # .build and .view are plain Ruby over entries (hashes), tested without Rails; .load fetches the open work items
    # a person can see from OpenProject in a fixed number of queries.
    module WorkItemRows
      # current_sprint: in a sprint that runs now; current_pi: in a train whose PI holds today, due within it or in a
      # running sprint (both set by .load).
      Entry = Struct.new(:id, :subject, :project_id, :parent_id, :type, :status, :assignee_id, :assignee_name, :priority,
                         :due, :current_sprint, :current_pi, :start, keyword_init: true)
      Project = Struct.new(:id, :name, :identifier, :label, :way, :portfolio, keyword_init: true)

      # The group of work in projects that belong to no portfolio.
      UNCATEGORIZED = "Uncategorized"
      VIEWS = %w[open sprint pi mine due_this_week overdue release milestones bugs].freeze
      # Which work items the list loads (8 November 2026): the open ones, the closed ones, or both; the Filter's All
      # open and Closed switch between them.
      STATES = %w[open closed all].freeze
      # Above this many open work items the list shows the first ones and says how many there are.
      LIMIT = 2000

      # Grouped by (12 November 2026, ADR 0039): see regroup.
      GROUP_BY = %w[project portfolio type status assignee priority none].freeze
      GROUP_KIND = { "portfolio" => "Portfolio", "type" => "Type", "status" => "Status", "assignee" => "Assignee", "priority" => "Priority" }.freeze

      class << self
        # The entries of one view: everything open, assigned to the person, due this week, or overdue.
        def view(entries, name, user_id:, today: Date.today)
          entries = entries.map { |entry| entry.is_a?(Entry) ? entry : Entry.new(**entry) }
          week_end = today + (7 - today.cwday)
          case name.to_s
          when "sprint" then entries.select(&:current_sprint)
          when "pi" then entries.select(&:current_pi)
          when "mine" then entries.select { |e| e.assignee_id && e.assignee_id == user_id }
          when "due_this_week" then entries.select { |e| e.due && e.due >= today && e.due <= week_end }
          when "overdue" then entries.select { |e| e.due && e.due < today }
          when "release" then release_scope(entries)
          when "milestones" then entries.select { |e| e.type == "Milestone" }
          when "bugs" then entries.select { |e| e.type == "Bug" }
          else entries
          end
        end

        # projects: Project structs in the order of Projects. Returns { groups: { name => info }, rows: [...] } with rows
        # in tree order per project: { id:, subject:, level:, group:, type:, status:, assignee_id:, assignee_name:,
        # priority:, start_text:, start_sort:, due_text:, due_sort:, facets: }.
        # gather_loose: false on a project's own list (9 November 2026), where every project keeps its own group.
        def build(entries, projects, gather_loose: true)
          # Top down (8 November 2026): a child sits under its parent also when that parent is in another project, so a
          # chain reads goal, key result, epic, feature, task; the chain stands in the project of its top.
          entries = entries.map { |entry| entry.is_a?(Entry) ? entry : Entry.new(**entry) }
          ids = entries.to_set(&:id)
          children = entries.group_by { |item| ids.include?(item.parent_id) ? item.parent_id : nil }
          tops = (children[nil] || []).group_by(&:project_id)
          names = projects.to_h { |project| [project.id, project.name] }
          groups = {}
          rows = []
          # Work in no portfolio (8 November 2026) gathers last under Uncategorized, a group like a portfolio's; each of
          # its rows names its project.
          loose, placed = gather_loose ? projects.partition { |project| uncategorized?(project) } : [[], projects]
          placed.each do |project|
            items = tops[project.id]
            next if items.nil? || items.empty?

            kind = [project.label, project.way].compact.join(" · ")
            groups[project.name] = { id: project.id, identifier: project.identifier, kind: kind.empty? ? nil : kind,
                                     owner: project.portfolio && "portfolio #{project.portfolio}" }
            walk(items, 0, project.name, project.id, children, rows, names)
          end
          loose_items = loose.flat_map { |project| tops[project.id] || [] }
          unless loose_items.empty?
            groups[UNCATEGORIZED] = { id: nil, identifier: nil, kind: nil, owner: "not in a portfolio" }
            loose.each { |project| walk(tops[project.id] || [], 0, UNCATEGORIZED, nil, children, rows, names) }
          end
          { groups:, rows: }
        end

        # Grouped by (12 November 2026, ADR 0039): project (the list's own grouping), portfolio, type, status, assignee,
        # priority or not grouped. Another grouping than by project or portfolio lists the work items flat, each naming
        # its project; the groups follow the order in which their values first come.
        def regroup(built, by, projects)
          by = by.to_s
          return built if by == "project" || !GROUP_BY.include?(by)
          return { groups: {}, rows: built[:rows].map { |row| row.merge(group: nil) } } if by == "none"

          portfolio = projects.to_h { |project| [project.name, project.portfolio] }
          value = lambda do |row|
            case by
            when "portfolio" then portfolio[row[:group]] || UNCATEGORIZED
            when "type" then row[:type] || "Not set"
            when "status" then row[:status] || "Not set"
            when "assignee" then row[:assignee_name] || "Unassigned"
            else row[:priority] || "Not set"
            end
          end
          keyed = built[:rows].map { |row| [row, value.call(row)] }
          order = keyed.map(&:last).uniq
          rows = keyed.each_with_index.sort_by { |(_, v), i| [order.index(v), i] }.map do |(row, v), _|
            by == "portfolio" ? row.merge(group: v) : row.merge(group: v, level: 0, from: row[:from] || row[:group])
          end
          { groups: order.to_h { |v| [v, { id: nil, identifier: nil, kind: GROUP_KIND[by], owner: nil }] }, rows: }
        end

        # The Filter's Start date (9 November 2026): started, this week, later, or none.
        def start_group(date, today: Date.today)
          return "No start date" if date.nil?
          return "Started" if date <= today

          date <= today + (7 - today.cwday) ? "This week" : "Later"
        end

        def due_text(date, today: Date.today)
          return "no date" if date.nil?

          date.year == today.year ? "#{date.day} #{Date::ABBR_MONTHNAMES[date.month]}" : "#{date.day} #{Date::ABBR_MONTHNAMES[date.month]} #{date.year}"
        end

        # The epic of the coming release: the one named for its scope, else the first epic named Release.
        def release_epic(entries)
          epics = entries.select { |e| e.type == "Epic" && e.subject.to_s.start_with?("Release") }
          epics.find { |e| e.subject.to_s.end_with?("scope") } || epics.first
        end

        # That epic and everything under it, as OpAllWorkItems' Release 16.5 scope.
        def release_scope(entries)
          epic = release_epic(entries)
          return [] unless epic

          ids = [epic.id]
          loop do
            more = entries.select { |e| ids.include?(e.parent_id) && !ids.include?(e.id) }.map(&:id)
            break if more.empty?

            ids += more
          end
          entries.select { |e| ids.include?(e.id) }
        end

        # The state that All open and Closed give: both on is all, neither keeps the state as it is.
        def state_of(open:, closed:, current: "open")
          return "all" if open && closed
          return "open" if open
          return "closed" if closed

          current
        end

        # The work items a user can see in a state (open by default), and the projects they are in, from OpenProject.
        # within: a project, for its own list: its work items and those of the projects under it. Needs Rails.
        def load(user:, state: "open", within: nil)
          scope = ::WorkPackage.visible(user).joins(:status)
          scope = scope.where(project_id: within.self_and_descendants.select(:id)) if within
          scope = scope.where(statuses: { is_closed: state == "closed" }) unless state == "all"
          total = scope.count
          records = scope.includes(:type, :status, :assigned_to, :priority).order(:project_id, :id).limit(LIMIT).to_a
          running = running_sprints(records)
          pis = running_pis
          entries = records.map do |wp|
            in_sprint = running.include?(wp.try(:sprint_id))
            Entry.new(id: wp.id, subject: wp.subject, project_id: wp.project_id, parent_id: wp.parent_id, type: wp.type&.name,
                      status: wp.status&.name, assignee_id: wp.assigned_to_id, assignee_name: wp.assigned_to&.name,
                      priority: wp.priority&.name, due: wp.due_date, start: wp.start_date, current_sprint: in_sprint,
                      current_pi: pis.any? { |ids, range| ids.include?(wp.project_id) && (in_sprint || (wp.due_date && range.cover?(wp.due_date))) })
          end
          { entries:, projects: projects_of(records.map(&:project_id).uniq), total: }
        end

        private

        # The ids of the sprints that run now, among those of the records (OpenProject's backlogs).
        def running_sprints(records)
          ids = records.filter_map { |wp| wp.try(:sprint_id) }.uniq
          return [] if ids.empty? || !defined?(::Sprint)

          ::Sprint.where(id: ids).select { |s| s.respond_to?(:active?) ? s.active? : false }.map(&:id)
        rescue StandardError
          []
        end

        # [[project ids of a train and what is under it, the dates of its PI]] for every PI that holds today.
        def running_pis(today = Date.today)
          return [] unless defined?(::Planniq::ProgramIncrement)

          ::Planniq::ProgramIncrement.where(start_date: ..today).includes(:project).to_a.filter_map do |pi|
            range = pi.start_date..pi.end_date
            next unless range.cover?(today) && pi.project

            [[pi.project.id] + pi.project.descendants.pluck(:id), range]
          end
        rescue StandardError
          []
        end

        # A project in no portfolio, that is no portfolio itself.
        def uncategorized?(project)
          project.portfolio.nil? && project.label != "Portfolio"
        end

        # home: the id of the group's project; a row from elsewhere names its project (in Uncategorized, every row).
        def walk(items, level, group, home, children, rows, names = {})
          items.sort_by(&:id).each do |item|
            rows << row(item, level, group, (names[item.project_id] if item.project_id != home))
            walk(children[item.id] || [], level + 1, group, home, children, rows, names)
          end
        end

        # from: the project of a work item that stands under a parent in another project.
        def row(item, level, group, from = nil)
          {
            id: item.id, subject: item.subject, level:, group:, from:, type: item.type, status: item.status,
            assignee_id: item.assignee_id, assignee_name: item.assignee_name, priority: item.priority,
            start_text: due_text(item.start), start_sort: item.start&.iso8601,
            due_text: due_text(item.due), due_sort: item.due&.iso8601,
            facets: { "Type" => item.type || "Not set", "Status" => item.status || "Not set", "Priority" => item.priority || "Not set", "Start date" => start_group(item.start) }
          }
        end

        # The projects in the order of Projects (their place in the tree), with label, way of working and portfolio.
        def projects_of(ids)
          return [] if ids.empty?

          settings = Attributes.read
          values = ProjectRows.attribute_values(ids, settings)
          projects = ::Project.where(id: ids).order(:lft).to_a
          portfolios = ::Project.where(workspace_type: "portfolio").to_a
          projects.map do |project|
            v = values[project.id] || {}
            kind = %w[portfolio program].include?(project.workspace_type.to_s) ? project.workspace_type.to_sym : v[:level]
            portfolio = portfolios.find { |p| p.lft < project.lft && p.rgt > project.rgt }
            Project.new(id: project.id, name: project.name, identifier: project.identifier, label: ProjectRows.label(kind),
                        way: v[:way] && WaysOfWorking.way(v[:way])&.label, portfolio: portfolio&.name)
          end
        end
      end
    end
  end
end

