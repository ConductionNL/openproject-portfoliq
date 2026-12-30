# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/my_hours"

# My hours as a calendar (OpResources): allocations spread over the working days, and planned hours moved.
class MyHoursTest < Minitest::Test
  M = OpenProject::Planniq::MyHours
  MON = Date.new(2026, 10, 12)

  def test_an_allocation_spreads_over_the_working_days_and_skips_time_off
    plan = M.spread([{ project_id: 1, hours: 10, from: MON, to: MON + 13 }], from: MON, to: MON + 13, off: [MON + 2])
    assert_equal 9, plan.keys.length
    assert_in_delta 2.0, plan[MON][1]
    refute plan.key?(MON + 5), "no hours on Saturday"
    refute plan.key?(MON + 2), "no hours on a day off"
  end

  def test_a_shift_moves_planned_hours_and_never_more_than_there_are
    plan = M.spread([{ project_id: 1, hours: 10, from: MON, to: MON + 4 }], from: MON, to: MON + 4)
    M.apply(plan, [{ project_id: 1, from: MON, to: MON + 1, hours: 5 }])
    assert_in_delta 0.0, plan[MON][1]
    assert_in_delta 4.0, plan[MON + 1][1]
  end

  def test_short_names
    assert_equal "NR", M.short("Northwind rollout Lyon")
    assert_equal "TE", M.short("Team")
  end
end
