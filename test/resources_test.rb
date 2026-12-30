# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/resources"

# Resource management (change resources): capacity after time off, allocated hours, and whether an allocation fits.
class ResourcesTest < Minitest::Test
  R = OpenProject::Planniq::Resources
  MON = Date.new(2026, 10, 12)

  def test_weeks_start_on_monday
    assert_equal [MON, MON + 7], R.weeks(Date.new(2026, 10, 14), 2)
  end

  def test_time_off_lowers_the_capacity
    off = [[Date.new(2026, 10, 23), Date.new(2026, 10, 23)]]
    assert_equal 40.0, R.capacity(40, MON, off)
    assert_equal 32.0, R.capacity(40, MON + 7, off)
    assert_equal 1, R.days_off(MON + 7, off)
  end

  def test_allocations_count_in_the_weeks_they_overlap
    allocations = [{ hours: 20, from: MON, to: MON + 4 }, { hours: 10, from: nil, to: nil }]
    assert_equal 30.0, R.allocated(allocations, MON)
    assert_equal 10.0, R.allocated(allocations, MON + 7)
  end

  def test_over_capacity_turns_the_week_red_and_allocate_warns
    allocations = [{ project_id: 1, hours: 30 }]
    weeks = R.weeks(MON, 2)
    fit = R.fit({ project_id: 2, hours: 16, from: MON, to: MON + 4 }, weeks:, contract: 40, time_off: [], allocations:)
    refute fit[:fits]
    assert_equal [MON], fit[:over]

    ok = R.fit({ project_id: 2, hours: 8 }, weeks:, contract: 40, time_off: [], allocations:)
    assert ok[:fits]
    assert_equal [true, false], R.load(weeks, contract: 40, time_off: [[MON, MON + 1]], allocations:).map { |w| w[:over] }
  end

  def test_the_most_on_one_project
    fit = R.fit({ project_id: 1, hours: 10 }, weeks: R.weeks(MON, 1), contract: 40, time_off: [], allocations: [{ project_id: 1, hours: 20 }], max_on_one: 60)
    assert fit[:too_much]
    refute fit[:fits]
  end
end
