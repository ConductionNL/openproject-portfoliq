# frozen_string_literal: true

module OpenProject
  module Planniq
    # A Scrum team's Sprint report and Flow (9 November 2026, ADR 0039), as the twin's team page (op-agile.js) and
    # OpenProject's own agile list: every sprint with previous and next, burndown and burnup with the scope line,
    # created against resolved over the last seven sprints, the work items completed, unfinished and added after the
    # start, and the epics the sprint works on; Flow shows what was open and done per day over the last 20 working days,
    # lead time and, where a start date is set, cycle time. From OpenProject's sprints, work items and journals.
    module TeamReports
      module_function

      def report(project, sprint_id = nil, today: Date.today)
        sprints = ::Sprint.for_project(project).where.not(start_date: nil).order(:start_date).to_a
        return { sprints: [] } if sprints.empty?

        current = ::Sprint.for_project(project).not_completed.order_by_date.first
        sprint = sprints.find { |s| s.id.to_s == sprint_id.to_s } || current || sprints.last
        i = sprints.index(sprint)
        wps = sprint.work_packages_for(project).includes(:status, :type, :assigned_to, :parent).to_a
        closed = AgilePages.closed_dates(wps.select { |wp| wp.status&.is_closed }.map(&:id))
        burn = AgilePages.burn(sprint, project)
        scope = burn[:days].select { |day| day <= today }.map { |day| [day, wps.select { |wp| wp.created_at.to_date <= [day, sprint.start_date].max }.sum { |wp| wp.story_points.to_i }] }
        done = burn[:left].map { |day, left| [day, burn[:total] - left] }
        added = wps.select { |wp| wp.created_at.to_date > sprint.start_date }
        {
          sprints:, sprint:, previous: i.positive? ? sprints[i - 1] : nil, following: sprints[i + 1], burn:, scope:, done:,
          completed: wps.select { |wp| wp.status&.is_closed }, unfinished: wps.reject { |wp| wp.status&.is_closed }, added:,
          created_resolved: created_resolved(project, sprints[[0, i - 6].max..i]),
          epics: epics(wps), closed:
        }
      end

      def created_resolved(project, sprints)
        ids = ::WorkPackage.where(project:).ids
        closed = AgilePages.closed_dates(::WorkPackage.where(id: ids).joins(:status).where(statuses: { is_closed: true }).ids)
        sprints.map do |s|
          range = s.start_date..(s.finish_date || s.start_date)
          { sprint: s, created: ::WorkPackage.where(project:, created_at: range.first.beginning_of_day..range.last.end_of_day).count,
            resolved: closed.values.count { |d| range.cover?(d) } }
        end
      end

      def epics(wps)
        found = wps.filter_map { |wp| [wp.parent, wp.parent&.parent].compact.find { |p| p.type&.name == "Epic" } }.uniq
        found.map do |epic|
          kids = epic.children.includes(:status).to_a
          { epic:, done: kids.count { |k| k.status&.is_closed }, total: kids.length }
        end
      end

      def flow(project, today: Date.today, days: 20)
        wps = ::WorkPackage.where(project:).includes(:status, :type).to_a
        closed = AgilePages.closed_dates(wps.select { |wp| wp.status&.is_closed }.map(&:id))
        list = []
        day = today
        while list.length < days
          list.unshift(day) unless day.saturday? || day.sunday?
          day -= 1
        end
        bands = list.map do |d|
          made = wps.count { |wp| wp.created_at.to_date <= d }
          finished = closed.values.count { |c| c <= d }
          { day: d, done: finished, open: made - finished }
        end
        lead = closed.filter_map { |id, c| wp = wps.find { |w| w.id == id }; wp && (c - wp.created_at.to_date).to_i }
        cycle = closed.filter_map { |id, c| wp = wps.find { |w| w.id == id }; wp&.start_date && (c - wp.start_date).to_i }
        { bands:, lead:, cycle:, throughput: closed.values.count { |c| c > today - 28 } / 4.0,
          items: closed.keys.filter_map { |id| wps.find { |w| w.id == id } }.last(30), closed: }
      end

      def percentile(list, share)
        return nil if list.empty?

        sorted = list.sort
        sorted[[(sorted.length * share).ceil - 1, 0].max]
      end
    end
  end
end
