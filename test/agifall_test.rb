# frozen_string_literal: true

require "test_helper"
require "ostruct"
require "open_project/planniq/agifall"

# The sums of an Agifall stage: its state, forecast, tolerances and chart.
class AgifallTest < Minitest::Test
  A = OpenProject::Planniq::Agifall

  def test_the_first_stage_that_is_not_closed_is_running
    done = OpenStruct.new(closed_on: Date.new(2026, 9, 25))
    now = OpenStruct.new(closed_on: nil)
    later = OpenStruct.new(closed_on: nil)
    assert_equal now, A.current([done, now, later])
    assert_equal %i[done now next], [done, now, later].map { |stage| A.state(stage, now) }
  end

  def test_a_forecast_counts_working_days_at_the_velocity
    # 18 points left at 18 a sprint is ten working days from Monday 12 October.
    assert_equal Date.new(2026, 10, 26), A.forecast(left: 18, velocity: 18, today: Date.new(2026, 10, 12))
    assert_nil A.forecast(left: 18, velocity: 0, today: Date.new(2026, 10, 12))
  end

  def test_the_forecast_of_the_spec_is_within_tolerance
    time = A.time(forecast: Date.new(2026, 11, 4), finish: Date.new(2026, 10, 30), tolerance: 7)
    assert_equal({ late: 5, state: :within }, time)
  end

  def test_past_the_tolerance_is_over
    assert_equal :over, A.time(forecast: Date.new(2026, 11, 9), finish: Date.new(2026, 10, 30), tolerance: 7)[:state]
    assert_equal :on_time, A.time(forecast: Date.new(2026, 10, 29), finish: Date.new(2026, 10, 30), tolerance: 7)[:state]
  end

  def test_cost_is_within_its_percentage
    assert_equal :within, A.cost(forecast: 66_000, budget: 64_000, percent: 10)
    assert_equal :over, A.cost(forecast: 71_000, budget: 64_000, percent: 10)
  end

  def test_needed_is_the_pace_to_the_stage_end
    assert_equal 26, A.needed(left: 26, today: Date.new(2026, 11, 6), finish: Date.new(2026, 11, 20))
    assert_nil A.needed(left: 26, today: Date.new(2026, 11, 21), finish: Date.new(2026, 11, 20))
  end

  def test_only_the_running_stage_closes
    done = OpenStruct.new(closed_on: Date.new(2026, 9, 25))
    now = OpenStruct.new(closed_on: nil)
    later = OpenStruct.new(closed_on: nil)
    assert A.closable?(now, now)
    refute A.closable?(later, now)
    refute A.closable?(done, now)
  end

  def test_only_the_last_closed_stage_opens_again
    first = OpenStruct.new(closed_on: Date.new(2026, 9, 25))
    second = OpenStruct.new(closed_on: Date.new(2026, 10, 30))
    now = OpenStruct.new(closed_on: nil)
    stages = [first, second, now]
    assert A.reopenable?(second, stages)
    refute A.reopenable?(first, stages)
    refute A.reopenable?(now, stages)
  end

  def test_a_stage_with_good_values_has_no_problems
    assert_empty stage_problems(Date.new(2026, 10, 1), Date.new(2026, 10, 30))
    assert_empty stage_problems(nil, nil)
  end

  def test_a_stage_needs_both_dates_in_order
    assert_equal [:both_dates], stage_problems(Date.new(2026, 10, 1), nil)
    assert_equal [:end_before_start], stage_problems(Date.new(2026, 10, 30), Date.new(2026, 10, 1))
  end

  def test_a_figure_is_not_negative
    assert_equal [:negative], A.problems(starts_on: nil, ends_on: nil, tolerance_days: -1, tolerance_percent: 0)
    assert_equal [:negative], A.problems(starts_on: nil, ends_on: nil, tolerance_days: 0, tolerance_percent: 0, money: [nil, -5])
  end

  def test_the_chart_runs_to_the_tolerance
    items = [{ points: 8, closed_on: Date.new(2026, 10, 7) }, { points: 8, closed_on: nil }]
    chart = A.chart(start: Date.new(2026, 10, 5), finish: Date.new(2026, 10, 16), limit: Date.new(2026, 10, 23),
                    forecast: Date.new(2026, 10, 20), items:, today: Date.new(2026, 10, 9))
    assert_operator chart[:end_x], :<, chart[:limit_x]
    assert_equal 680, chart[:limit_x]
    assert_includes chart[:forecast], " "
    assert_equal 5, chart[:actual].split.length
  end

  private

  def stage_problems(starts_on, ends_on)
    A.problems(starts_on:, ends_on:, tolerance_days: 7, tolerance_percent: 10, money: [64_000, nil])
  end
end
