# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Resource management across projects (change resources, ADRs 0031, 0038; OpResources): each person's capacity per
    # week from their contract and time off, the hours allocated to projects, open roles and whether an allocation
    # fits. OpenProject's own resource planner needs the Enterprise token, so allocations are planniq's. Plain Ruby,
    # tested without Rails; ResourcesPage loads.
    module Resources
      WEEKS = 6
      DAY = 8
      # The most of a person's week on one project when they set none, in percent.
      MAX_ON_ONE = 100

      class << self
        def monday(date) = date - (date.cwday - 1)

        # The Mondays of count weeks from the week of a day.
        def weeks(from, count = WEEKS) = Array.new(count) { |i| monday(from) + (i * 7) }

        # Working days of a week a person is away: time_off is [[from, to], ...].
        def days_off(week, time_off)
          days = (week..(week + 4)).to_a
          days.count { |d| time_off.any? { |from, to| d >= from && d <= to } }
        end

        # Contract hours of a week less a fifth of them for each working day away.
        def capacity(contract, week, time_off)
          contract.to_f * (5 - days_off(week, time_off)) / 5
        end

        # Hours an allocation gives in a week: { hours:, from:, to: } per week, for the weeks it overlaps.
        def allocated(allocations, week)
          allocations.sum do |a|
            from = a[:from] || week
            to = a[:to] || (week + 4)
            from <= week + 4 && to >= week ? a[:hours].to_f : 0
          end
        end

        # A person's weeks: [{ week:, capacity:, allocated:, over: }].
        def load(weeks, contract:, time_off:, allocations:)
          weeks.map do |week|
            cap = capacity(contract, week, time_off)
            used = allocated(allocations, week)
            { week:, capacity: cap, allocated: used, over: used > cap }
          end
        end

        # Whether a new allocation fits: { fits:, over: [weeks over capacity], too_much: (more than the most on one
        # project), weeks: }.
        def fit(new_allocation, weeks:, contract:, time_off:, allocations:, max_on_one: MAX_ON_ONE)
          span = weeks.select { |w| (new_allocation[:from] || w) <= w + 4 && (new_allocation[:to] || w + 4) >= w }
          rows = load(span, contract:, time_off:, allocations: allocations + [new_allocation])
          on_project = allocations.select { |a| a[:project_id] == new_allocation[:project_id] }.sum { |a| a[:hours].to_f } + new_allocation[:hours].to_f
          too_much = contract.to_f.positive? && on_project > contract.to_f * max_on_one.to_f / 100
          over = rows.select { |r| r[:over] }.map { |r| r[:week] }
          { fits: over.empty? && !too_much, over:, too_much:, weeks: rows }
        end
      end
    end
  end
end
