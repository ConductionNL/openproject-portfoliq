# frozen_string_literal: true

module OpenProject
  module Planniq
    # A project's Roadmaps (OpGantt): the lanes of its releases, each with its epics and features, and the month of
    # work items and meetings. The rules are in Roadmap. Needs Rails.
    module RoadmapPage
      TYPES = %w[Epic Feature].freeze

      class << self
        def lanes(project, user, today: Date.today)
          versions = project.versions.to_a.sort_by { |v| [v.effective_date || Date.new(9999), v.name] }
          items = ::WorkPackage.visible(user).where(project:).joins(:type).where(types: { name: TYPES }).includes(:type, :status).order(:id).to_a
          rows = versions.map { |v| lane(v, items.select { |wp| wp.version_id == v.id }, today) }
          loose = items.select { |wp| wp.version_id.nil? }
          rows << lane(nil, loose, today) if loose.any?
          bars = rows.flat_map { |r| r[:bars] }
          weeks = Roadmap.weeks(bars.flat_map { |b| [b[:from], b[:to]] } + rows.map { |r| r[:target] }, today:)
          { lanes: rows, weeks:, today:, items: bars.length, releases: versions.length,
            milestones: ::WorkPackage.visible(user).where(project:).joins(:type).where(types: { name: "Milestone" }).count }
        end

        # { weeks:, month:, items: { date => [work items] }, meetings: { date => [meetings] } } of the month around day.
        def month(project, user, day)
          weeks = Roadmap.month(day)
          days = weeks.first.first..weeks.last.last
          items = ::WorkPackage.visible(user).where(project:, due_date: days).includes(:type).order(:id).group_by(&:due_date)
          meetings = defined?(::Meeting) ? ::Meeting.where(project:, start_time: days.first.beginning_of_day..days.last.end_of_day).order(:start_time).group_by { |m| m.start_time.to_date } : {}
          { weeks:, month: Date.new(day.year, day.month, 1), items:, meetings: }
        end

        private

        def lane(version, items, today)
          target = version&.effective_date
          closed = ::WorkPackage.where(id: items.map(&:id)).joins(:status).where(statuses: { is_closed: true }).count
          bars = items.map { |wp| bar(wp, target) }
          { version:, name: version&.name, target:, bars:, total: items.length, done: closed,
            state: Roadmap.state(target, bars.any? { |b| b[:from] <= today }) }
        end

        def bar(wp, target)
          from, to = Roadmap.span(wp.start_date, wp.due_date, wp.created_at.to_date, target)
          under = wp.descendants.joins(:status).pluck("statuses.is_closed")
          { wp:, from:, to:, done: under.count(true), total: under.length }
        end
      end
    end
  end
end
