# frozen_string_literal: true

module OpenProject
  module Planniq
    # What the overview of an Agifall project shows, from planniq's stages and OpenProject's sprints and work items.
    # A sprint belongs to the stage its start date falls in. Nil for a project without stages. Needs Rails.
    module AgifallPages
      BACKLOG = 5

      def self.load(project, user, today: Date.today)
        stages = ::Planniq::Stage.of(project).to_a
        return nil if stages.empty?

        current = Agifall.current(stages)
        all = AgilePages.sprints(project)
        rows = all[:rows].reverse.select { |row| in_stage?(row[:sprint], current) }
        items = stage_items(project, user, rows.map { |row| row[:sprint].id })
        closed = AgilePages.closed_dates(items.select { |wp| wp.status&.is_closed }.map(&:id))
        points = items.map { |wp| { points: wp.story_points.to_i, closed_on: closed[wp.id] } }
        left = items.reject { |wp| wp.status&.is_closed }.sum { |wp| wp.story_points.to_i }
        running = rows.find { |row| row[:sprint].active? }
        { stages:, current:, today:, sprints: rows, running:, velocity: all[:velocity], left:,
          backlog: backlog(items), roles: roles(project),
          **measures(current, left, all[:velocity], points, today) }
      end

      def self.measures(stage, left, velocity, points, today)
        return { forecast: nil, time: nil, cost: nil, needed: nil, chart: nil } unless stage&.ends_on && stage.starts_on

        forecast = Agifall.forecast(left:, velocity:, today:)
        {
          forecast:, time: forecast && Agifall.time(forecast:, finish: stage.ends_on, tolerance: stage.tolerance_days),
          cost: stage.budget && stage.forecast_cost && Agifall.cost(forecast: stage.forecast_cost, budget: stage.budget, percent: stage.tolerance_percent),
          needed: Agifall.needed(left:, today:, finish: stage.ends_on),
          chart: Agifall.chart(start: stage.starts_on, finish: stage.ends_on, limit: stage.limit, forecast:, items: points, today:)
        }
      end

      def self.in_stage?(sprint, stage)
        return false unless stage&.starts_on && stage.ends_on && sprint.start_date

        sprint.start_date.between?(stage.starts_on, stage.ends_on)
      end

      def self.stage_items(project, user, sprint_ids)
        ::WorkPackage.visible(user).where(project:, sprint_id: sprint_ids).includes(:status, :type, :sprint).to_a
      end

      # The open items of the stage in the order the sprints come, the milestone at its date.
      def self.backlog(items)
        items.reject { |wp| wp.status&.is_closed }.sort_by { |wp| [wp.sprint&.start_date || Date.new(9999), wp.position.to_i, wp.id] }.first(BACKLOG)
      end

      def self.roles(project)
        rows = ::Planniq::RegisterItem.of(project)["board"] || []
        people = ::User.active.select { |user| rows.any? { |row| row.name == user.name } }.index_by(&:name)
        rows.map { |row| { name: row.name, role: row.detail, user: people[row.name] } }
      end
    end
  end
end
