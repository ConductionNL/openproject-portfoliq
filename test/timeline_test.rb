# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/timeline"

# The scale of Timelines (change timelines): months, bars cut at the edges, milestones, scenarios and late
# dependencies.
class TimelineTest < Minitest::Test
  T = OpenProject::Planniq::Timeline
  TODAY = Date.new(2026, 10, 14)

  def scale = T.scale(today: TODAY)

  def test_the_scale_runs_fifteen_months_from_three_before_today
    s = scale
    assert_equal Date.new(2026, 7, 1), s[:from]
    assert_equal Date.new(2027, 9, 30), s[:to]
    assert_equal 15, s[:months].length
    assert_in_delta 100.0, s[:months].sum { |m| m[:width] }, 0.01
    assert_equal Date.new(2026, 10, 1), T.scale(today: TODAY, offset: 3)[:from]
  end

  def test_the_roadmap_runs_thirteen_weeks_from_the_monday_of_last_week
    w = T.weeks(today: TODAY)
    assert_equal :week, w[:unit]
    assert_equal 13, w[:months].length
    assert_equal 1, w[:from].cwday
    assert_operator w[:from], :<=, TODAY - 7
    assert_operator w[:from], :>, TODAY - 14
    assert_equal w[:from] + 90, w[:to]
    assert_equal w[:from] + 28, T.weeks(today: TODAY, offset: 1)[:from]
  end

  def test_the_global_page_runs_to_the_end_of_next_year_and_folds_the_two_after
    through = T.horizon(TODAY)
    assert_equal Date.new(2027, 12, 31), through
    w = T.weeks(today: TODAY, through:)
    assert_operator w[:to], :>=, through
    assert_operator w[:to] - 7, :<, through
    m = T.scale(today: TODAY, through:)
    assert_equal Date.new(2027, 12, 31), m[:to]
    assert_equal 18, m[:months].length
    later = T.later_years(w, TODAY)
    assert_equal [2028, 2029], later.map { |y| y[:year] }
    assert_equal Date.new(2028, 1, 3), later.first[:units].first
    assert(later.first[:units].all? { |d| d.year == 2028 && d.monday? })
    assert_equal 12, T.later_years(m, TODAY).last[:units].length
  end

  def test_a_bar_is_cut_at_the_edges
    bar = T.place(Date.new(2026, 1, 1), Date.new(2026, 8, 1), scale)
    assert bar[:cut_start]
    refute bar[:cut_end]
    assert_equal 0, bar[:left]

    assert_nil T.place(Date.new(2025, 1, 1), Date.new(2025, 3, 1), scale)
    assert_nil T.place(nil, nil, scale)
    assert T.place(Date.new(2027, 1, 1), Date.new(2028, 1, 1), scale)[:cut_end]
  end

  def test_one_date_is_a_thin_bar_and_dates_the_wrong_way_round_are_turned
    assert_operator T.place(nil, Date.new(2026, 12, 1), scale)[:width], :>=, 0.4
    assert_equal T.place(Date.new(2026, 9, 1), Date.new(2026, 12, 1), scale), T.place(Date.new(2026, 12, 1), Date.new(2026, 9, 1), scale)
  end

  def test_a_day_has_its_spot
    assert_in_delta 0.11, T.spot(Date.new(2026, 7, 1), scale), 0.01
    assert_nil T.spot(Date.new(2030, 1, 1), scale)
  end

  def test_a_scenario_moves_milestones_of_its_projects
    milestones = [{ id: 1, subject: "Go-live", project_id: 41, project: "Lyon", due: Date.new(2026, 11, 2) },
                  { id: 2, subject: "Kick-off", project_id: 42, due: Date.new(2026, 11, 9) }]
    impact = T.impact(milestones, { "41" => 14 })

    assert_equal [1], impact.map { |i| i[:id] }
    assert_equal Date.new(2026, 11, 16), impact.first[:to]
    assert_equal Date.new(2026, 11, 9), T.shift(Date.new(2026, 11, 9), 42, { 41 => 14 })
  end

  def test_late_dependencies_and_load
    assert T.late?(Date.new(2026, 11, 2), Date.new(2026, 11, 1))
    refute T.late?(Date.new(2026, 11, 2), Date.new(2026, 11, 3))
    refute T.late?(nil, Date.new(2026, 11, 3))
    assert_equal :over, T.load(27, 24)[:state]
    assert_equal :none, T.load(10, nil)[:state]
  end
end
