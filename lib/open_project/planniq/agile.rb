# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The rules and computations of boards, backlogs, sprints and team pages (change boards-backlogs-teams, ADR 0027):
    # WIP limits, swimlanes, the On hold and Overdue filters, sprint days, burndown, velocity, carry-over and Split.
    # Plain Ruby over cards and sprints (hashes or structs), tested without Rails. OpenProject keeps the data: work
    # packages with story points and its own Sprint with goals; planniq adds capacity, goal met and the retrospective
    # action (Planniq::SprintNote) and a Ready attribute.
    module Agile
      Card = Struct.new(:id, :subject, :type, :status, :closed, :project_id, :project_name, :portfolio, :team,
                        :assignee_id, :assignee_name, :due, :points, :train, :version, :priority, :locked, :pi, keyword_init: true)

      LANES = %w[none project portfolio team assignee type train].freeze
      # The lanes the global page offers and the ones a project's board offers (OpAllBoards, OpBoards).
      # What the global boards show: work that is delivered. Goals, objectives and risks have their own pages.
      BOARD_TYPES = ["Epic", "Feature", "User story", "Task", "Bug"].freeze
      GLOBAL_LANES = %w[project portfolio team assignee none].freeze
      PROJECT_LANES = %w[assignee type none].freeze
      FILTERS = %w[on_hold overdue].freeze
      ON_HOLD = ["On hold", "Waiting", "Blocked"].freeze
      # A person's own limit of work in progress on My work (OpAllBoards: "Your limit is 2 in progress at a time").
      PERSONAL_LIMIT = 2
      DEFAULT_LIMITS = { "In progress" => 4, "In development" => 4, "In review" => 3 }.freeze
      # The longest a story should be to meet the definition of ready (OpBacklogs: "8 points or less").
      STORY_MAX = 8

      class << self
        def card(value) = value.is_a?(Card) ? value : Card.new(**value)

        # :none without a limit, else :under, :at or :over.
        def wip_state(count, limit)
          return :none if limit.nil? || limit.to_i <= 0
          return :over if count > limit.to_i
          return :at if count == limit.to_i

          :under
        end

        # The board's columns: one per status in the given order, with its cards, count, limit and WIP state.
        def columns(cards, statuses:, limits: {})
          cards = cards.map { |c| card(c) }
          by_status = cards.group_by(&:status)
          statuses.map do |status|
            items = by_status[status] || []
            limit = limits[status]
            { status:, cards: items, count: items.length, limit:, wip: wip_state(items.length, limit) }
          end
        end

        # The statuses of the cards in the order of OpenProject's statuses (order: names by position).
        def statuses_of(cards, order:)
          present = cards.map { |c| card(c).status }.uniq
          order.select { |name| present.include?(name) } + (present - order).compact.sort
        end

        # Lanes by an attribute: [{ key:, title:, count:, counts: { status => n }, cards: }], biggest first, the lane
        # without a value last. "none" is one lane with everything.
        # order: lane values to show first and in that order, also when empty (the portfolio board shows every portfolio).
        def lanes(cards, by:, order: nil)
          cards = cards.map { |c| card(c) }
          by = "none" unless LANES.include?(by.to_s)
          return [lane("all", nil, cards)] if by.to_s == "none"

          groups = cards.group_by { |c| lane_value(c, by.to_s) }
          if order
            fixed = order.map { |key| lane(key, key, groups[key] || []) }
            rest = groups.reject { |key, _| key.nil? || order.include?(key) }.sort_by { |key, items| [-items.length, key.to_s] }
            return fixed + rest.map { |key, items| lane(key, key, items) } + (groups[nil] ? [lane("unset", nil, groups[nil])] : [])
          end
          named = groups.reject { |key, _| key.nil? }.sort_by { |key, items| [-items.length, key.to_s] }
          lanes = named.map { |key, items| lane(key, key, items) }
          lanes << lane("unset", nil, groups[nil]) if groups[nil]
          lanes
        end

        def filter(cards, name, today: Date.today)
          cards = cards.map { |c| card(c) }
          case name.to_s
          when "on_hold" then cards.select { |c| ON_HOLD.include?(c.status) }
          when "overdue" then cards.select { |c| c.due && c.due < today && !c.closed }
          else cards
          end
        end

        # Working days (Monday to Friday) from start to finish, both included.
        def working_days(start, finish)
          return [] if start.nil? || finish.nil? || finish < start

          (start..finish).reject { |day| day.saturday? || day.sunday? }
        end

        # [day, of] of a sprint today; day is 0 before it starts and capped at of after it ends.
        def sprint_day(start, finish, today: Date.today)
          days = working_days(start, finish)
          return [0, 0] if days.empty?

          [days.count { |day| day <= today }, days.length]
        end

        # Points left at the end of each working day up to today: items are { points:, closed_on: } (closed_on nil
        # when open). Returns [[day, left], ...].
        def burndown(items, start:, finish:, today: Date.today)
          total = items.sum { |item| item[:points].to_i }
          working_days(start, finish).select { |day| day <= today }.map do |day|
            done = items.select { |item| item[:closed_on] && item[:closed_on] <= day }.sum { |item| item[:points].to_i }
            [day, total - done]
          end
        end

        # The ideal line from all points on the first day to none on the last.
        def ideal(total, start:, finish:)
          days = working_days(start, finish)
          return [] if days.empty?
          return [[days.first, 0]] if days.length == 1

          days.each_with_index.map { |day, i| [day, (total.to_f * (days.length - 1 - i) / (days.length - 1)).round(1)] }
        end

        # SVG polyline points for values on a chart of width x height with a margin: index i of n on x, value on y.
        def polyline(values, n:, max:, width: 700, height: 180, margin: 20)
          return "" if values.empty? || n.to_i <= 0

          step = n > 1 ? (width - 2.0 * margin) / (n - 1) : 0
          scale = max.to_f.positive? ? (height - 2.0 * margin) / max : 0
          values.each_with_index.map { |v, i| "#{(margin + (i * step)).round},#{(height - margin - (v.to_f * scale)).round}" }.join(" ")
        end

        # Average points done over the last count sprints, rounded; nil without any.
        def velocity(done_per_sprint, last: 4)
          values = done_per_sprint.last(last)
          return nil if values.empty?

          (values.sum.to_f / values.length).round
        end

        # Working days of a stretch that fall in another: how long someone is away in a sprint.
        def days_away(from, to, start, finish)
          return 0 unless start && finish

          first = [from, start].max
          last = [to, finish].min
          first > last ? 0 : (first..last).count { |day| day.cwday <= 5 }
        end

        # How a sprint's goal went: met, partly or not_met; nil before anyone said so.
        def goal_state(met, partly)
          return :partly if partly
          return nil if met.nil?

          met ? :met : :not_met
        end

        # Points of a sprint: { planned:, done:, carry: } from items { points:, closed: }.
        def sprint_points(items)
          planned = items.sum { |item| item[:points].to_i }
          done = items.select { |item| item[:closed] }.sum { |item| item[:points].to_i }
          { planned:, done:, carry: planned - done }
        end

        # How points weigh on capacity: :none without a capacity, :over above it, else :ok.
        def load_state(points, capacity)
          return :none if capacity.nil? || capacity.to_i <= 0

          points > capacity.to_i ? :over : :ok
        end

        # Splits points over n stories, the larger ones first: 13 over 3 is [5, 4, 4].
        def split_points(points, n)
          n = n.to_i.clamp(2, 6)
          points = points.to_i
          base, rest = points.divmod(n)
          Array.new(n) { |i| base + (i < rest ? 1 : 0) }
        end

        # How many stories a split needs so each meets the definition of ready.
        def stories_needed(points)
          [(points.to_f / STORY_MAX).ceil, 2].max
        end

        # The coming Scrum events of a sprint, derived from its dates: [{ title:, on: }].
        # The most points an item may have in a sprint.
        def max_points = 8

        # What refinement still has to do with a backlog item, or nil: not estimated, too big, or not ready.
        def refine(points:, ready:)
          return :estimate if points.nil?
          return :split if points > max_points

          ready ? nil : :ready
        end

        # Which event of a sprint a meeting's title is, or nil.
        def event_of(title)
          { daily: /daily/i, review: /review/i, retrospective: /retro/i, planning: /planning/i, refinement: /refinement/i }.find { |_, words| title.to_s.match?(words) }&.first
        end

        def events(sprint_finish:, next_start: nil, today: Date.today)
          list = []
          list << { title: :daily, on: nil } if sprint_finish && sprint_finish >= today
          list << { title: :review, on: sprint_finish } if sprint_finish && sprint_finish >= today
          list << { title: :retrospective, on: sprint_finish } if sprint_finish && sprint_finish >= today
          list << { title: :planning, on: next_start } if next_start && next_start >= today
          list
        end

        private

        def lane(key, title, cards)
          { key: key.to_s, title:, count: cards.length, counts: cards.group_by(&:status).transform_values(&:length), cards: }
        end

        def lane_value(card, by)
          case by
          when "project" then card.project_name
          when "portfolio" then card.portfolio
          when "team" then card.team
          when "assignee" then card.assignee_name
          when "type" then card.type
          when "train" then card.train
          end
        end
      end
    end
  end
end
