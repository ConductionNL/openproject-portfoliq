# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/roadmap"

# A project's Roadmaps (OpGantt): the scale of weeks, bars, the state of a release and the month of the calendar.
class RoadmapTest < Minitest::Test
  R = OpenProject::Planniq::Roadmap
  MON = Date.new(2026, 10, 5)

  def test_the_weeks_hold_every_date_and_today
    weeks = R.weeks([MON + 2, MON + 50, nil], today: MON + 3)
    assert_equal MON, weeks.first
    assert_operator weeks.last + 6, :>=, MON + 50
    assert_equal 5, R.weeks([MON], today: MON).length
  end

  def test_a_bar_sits_on_the_scale_in_percent
    weeks = R.weeks([MON], today: MON)
    assert_equal 0.0, R.left(MON, weeks)
    assert_equal 20.0, R.left(MON + 7, weeks)
    assert_equal 20.0, R.width(MON, MON + 6, weeks)
  end

  def test_the_state_of_a_release
    assert_equal :none, R.state(nil, true)
    assert_equal :progress, R.state(MON, true)
    assert_equal :planned, R.state(MON, false)
  end

  def test_a_bar_falls_back_on_the_day_it_was_made_and_the_target
    assert_equal [MON, MON + 9], R.span(nil, nil, MON, MON + 9)
    assert_equal [MON, MON + 14], R.span(nil, nil, MON, nil)
    assert_equal [MON + 3, MON + 3], R.span(MON + 3, MON, MON, nil)
  end

  def test_the_month_starts_on_a_monday_and_holds_whole_weeks
    weeks = R.month(Date.new(2026, 11, 4))
    assert_equal Date.new(2026, 10, 26), weeks.first.first
    assert_equal Date.new(2026, 12, 6), weeks.last.last
    assert(weeks.all? { |w| w.length == 7 })
  end
end
