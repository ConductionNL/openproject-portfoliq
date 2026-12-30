# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Program increments of a train (change trains-and-pi, ADRs 0014, 0027, 0028, 0037; OpPiPlanning, OpEcPiPlanner,
    # OpEcSprintChange): the iterations of a PI, the iteration a date falls in, a team's load per iteration, slack of a
    # dependency against the providing sprint's real end, the confidence vote, and what a sprint change does. Plain
    # Ruby, tested without Rails; PiPages loads from OpenProject.
    module Pi
      KINDS = %w[extend shorten move].freeze
      ROAM = %w[Resolved Owned Accepted Mitigated].freeze
      # The most a running sprint may change on a train, in working days (OpEcSprintChange).
      MAX_CHANGE = 5

      class << self
        # [{ name:, start:, finish:, ip: }]: count iterations of weeks each from start, then the innovation and
        # planning iteration of ip_weeks. Iterations start on the start's weekday and end on the Friday before the next.
        def iterations(start, count: 5, weeks: 2, ip_weeks: 3)
          list = Array.new(count) do |i|
            from = start + (i * weeks * 7)
            { name: "I#{i + 1}", start: from, finish: friday_before(from + (weeks * 7)), ip: false }
          end
          from = start + (count * weeks * 7)
          list << { name: "IP", start: from, finish: friday_before(from + (ip_weeks * 7)), ip: true } if ip_weeks.to_i.positive?
          list
        end

        def friday_before(date)
          day = date - 1
          day -= 1 while day.saturday? || day.sunday?
          day
        end

        # The iteration a date falls in, by name, or nil.
        def iteration_of(date, iterations)
          return nil if date.nil?

          iterations.find { |it| date >= it[:start] && date <= it[:finish] }&.dig(:name)
        end

        # Working days from one date to another, negative when the second is earlier.
        def working_days_between(from, to)
          return 0 if from.nil? || to.nil? || from == to

          step = to > from ? 1 : -1
          range = step.positive? ? ((from + 1)..to) : ((to + 1)..from)
          step * range.count { |d| !d.saturday? && !d.sunday? }
        end

        # Shifts a date by working days.
        def add_working_days(date, days)
          step = days.negative? ? -1 : 1
          days.abs.times do
            date += step
            date += step while date.saturday? || date.sunday?
          end
          date
        end

        # A dependency's slack in working days: from the providing sprint's real end to the start of the sprint that
        # needs it. { slack:, state: :planned | :tight | :late }.
        def slack(provider_end, needed_by)
          return { slack: nil, state: :planned } if provider_end.nil? || needed_by.nil?

          days = working_days_between(provider_end, needed_by)
          state = if days.negative? then :late
                  elsif days < 2 then :tight
                  else :planned
                  end
          { slack: days, state: }
        end

        # A team's load per iteration: sprints are { start:, finish:, planned:, capacity: }; a sprint counts in the
        # iteration its end falls in. { "I1" => { planned:, capacity:, state: } }.
        def load(sprints, iterations)
          iterations.to_h do |it|
            in_it = sprints.select { |s| s[:finish] && s[:finish] >= it[:start] && s[:finish] <= it[:finish] }
            planned = in_it.sum { |s| s[:planned].to_i }
            capacity = in_it.sum { |s| s[:capacity].to_i }
            [it[:name], { planned:, capacity:, state: capacity.positive? && planned > capacity ? :over : :ok }]
          end
        end

        # The fist of five: { average:, count:, by_score: { 1..5 => n } }.
        def confidence(votes)
          votes = votes.map(&:to_i).select { |v| v.between?(1, 5) }
          { average: votes.empty? ? nil : (votes.sum.to_f / votes.length).round(1), count: votes.length,
            by_score: (1..5).to_h { |s| [s, votes.count(s)] } }
        end

        # The train's predictability (OpReleaseTrain): the actual business value of the committed objectives that have
        # one, against what was planned for them, in percent; nil before any is scored.
        def predictability(objectives)
          scored = objectives.select { |o| o[:committed] && o[:planned].to_i.positive? && !o[:actual].nil? }
          planned = scored.sum { |o| o[:planned].to_i }
          planned.positive? ? (100.0 * scored.sum { |o| o[:actual].to_i } / planned).round : nil
        end

        # What a sprint change does: { start:, finish:, past_pi_end:, too_big:, late: [dependencies], capacity: }.
        # sprint: { start:, finish:, capacity: }; dependencies: [{ name:, needed_by: }] that wait for this sprint.
        def change(sprint, kind:, days:, pi_end: nil, dependencies: [])
          days = days.to_i
          start = sprint[:start]
          finish = sprint[:finish]
          case kind.to_s
          when "extend" then finish = add_working_days(finish, days.abs)
          when "shorten" then finish = add_working_days(finish, -days.abs)
          when "move"
            start = add_working_days(start, days)
            finish = add_working_days(finish, days)
          end
          length = working_days_between(sprint[:start], sprint[:finish]) + 1
          new_length = working_days_between(start, finish) + 1
          capacity = sprint[:capacity] && length.positive? ? (sprint[:capacity].to_f * new_length / length).round : nil
          { start:, finish:, past_pi_end: !pi_end.nil? && finish > pi_end, too_big: days.abs > MAX_CHANGE,
            late: dependencies.select { |d| d[:needed_by] && d[:needed_by] <= finish }, capacity: }
        end
      end
    end
  end
end
