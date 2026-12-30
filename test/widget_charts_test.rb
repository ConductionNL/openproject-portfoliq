# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/widget_charts"

# Burndown and Velocity made for a widget (16 November 2026, design-system ADR 0039).
class WidgetChartsTest < Minitest::Test
  C = OpenProject::Planniq::WidgetCharts

  def burn(left)
    days = (0..9).map { |i| Date.new(2026, 11, 9) + i }
    { total: 40, days:, left: left.each_with_index.map { |v, i| [days[i], v] }, ideal: [] }
  end

  def test_a_sprint_on_the_ideal_line_is_on_track
    c = C.burndown(burn([40, 36, 31]))
    assert_equal 3, c[:day]
    assert_equal 10, c[:days]
    assert_equal 31, c[:now]
    assert_equal 31, c[:ideal_today]
    assert_equal :on_track, c[:state]
    assert_equal 9, c[:done]
    assert_in_delta 22.22, c[:today], 0.01
    assert_equal [0.0, 0.0], c[:left].first
    assert_equal [[0.0, 0.0], [100.0, 100.0]], c[:ideal]
    assert_equal [40, 20, 0], c[:ticks]
  end

  def test_behind_and_at_risk_by_how_far_above_the_ideal
    assert_equal :behind, C.burndown(burn([40, 40, 38]))[:state]
    assert_equal :at_risk, C.burndown(burn([40, 40, 40, 40, 40, 40]))[:state]
  end

  def test_no_working_days_no_chart
    assert_nil C.burndown(nil)
    assert_nil C.burndown({ total: 3, days: [], left: [] })
  end

  def test_velocity_bars_leave_room_above_the_highest_and_show_the_running_sprint
    rows = [{ sprint: "S1", planned: 20, done: 16 }, { sprint: "S2", planned: 18, done: 18 }]
    c = C.velocity(rows, average: 17, running: { name: "S3 (now)", planned: 20, done: 5 })
    assert_equal ["S1", "S2", "S3 (now)"], c[:bars].map { |b| b[:name] }
    assert_equal [false, false, true], c[:bars].map { |b| b[:now] }
    assert_equal 80.0, c[:bars].first[:planned_h]
    assert_equal 64.0, c[:bars].first[:done_h]
    assert_equal 68.0, c[:average_h]
    assert_nil C.velocity([], average: nil)
  end
end
