# frozen_string_literal: true

require_relative "test_helper"
require "open_project/planniq/demo_clock"

class DemoClockTest < Minitest::Test
  C = OpenProject::Planniq::DemoClock

  def test_whole_weeks_from_monday_to_monday
    assert_equal 0, C.weeks_between(Date.new(2026, 11, 2), Date.new(2026, 11, 8))
    assert_equal 1, C.weeks_between(Date.new(2026, 11, 8), Date.new(2026, 11, 9))
    assert_equal 3, C.weeks_between(Date.new(2026, 11, 4), Date.new(2026, 11, 25))
  end

  def test_only_planning_dates_move
    all = C::COLUMNS.values.flatten
    refute_includes all, "created_at"
    refute_includes all, "updated_at"
  end
end
