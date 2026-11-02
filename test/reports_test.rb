# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/reports"

# Reports (change reports): finding dashboards, their tab, cumulative flow, burn-up and cost by type.
class ReportsTest < Minitest::Test
  R = OpenProject::Planniq::Reports
  MON = Date.new(2026, 10, 12)

  def dashboards
    [{ name: "Velocity of the Workplace ART" }, { name: "Portfolio money" }, { name: "Team Core velocity and flow" }]
  end

  def test_find_a_dashboard_by_name
    assert_equal ["Velocity of the Workplace ART", "Team Core velocity and flow"], R.search(dashboards, "velocity").map { |d| d[:name] }
    assert_equal ["Team Core velocity and flow"], R.search(dashboards, "core VELOCITY").map { |d| d[:name] }
    assert_equal 3, R.search(dashboards, " ").length
  end

  def test_the_tab_follows_the_widgets
    assert_equal "agile", R.kind([{ "key" => "velocity" }, { "key" => "cumulative_flow" }, { "key" => "earned_value" }])
    assert_equal "money", R.kind([{ "key" => "earned_value" }, { "key" => "cost_by_type" }])
    assert_equal "classic", R.kind([])
    assert_equal [{ "key" => "velocity", "size" => "third" }], R.normalise([{ "key" => "velocity", "size" => "x" }, { "key" => "nope" }, { key: "velocity" }])
  end

  def test_cumulative_flow_counts_each_item_in_its_status_at_the_end_of_the_week
    changes = [{ id: 1, at: MON, status: "New" }, { id: 1, at: MON + 8, status: "In development" }, { id: 1, at: MON + 16, status: "Closed" },
               { id: 2, at: MON + 9, status: "New" }]
    flow = R.cumulative_flow(changes, [MON, MON + 7, MON + 14])

    assert_equal({ "New" => 1 }, flow[0][:counts])
    assert_equal({ "In development" => 1, "New" => 1 }, flow[1][:counts])
    assert_equal({ "Closed" => 1, "New" => 1 }, flow[2][:counts])
  end

  def test_burn_up_and_cost_by_type
    items = [{ points: 5, created: MON, closed: MON + 3 }, { points: 8, created: MON + 8, closed: nil }]
    assert_equal [[5, 5], [13, 5]], R.burn_up(items, [MON, MON + 7]).map { |w| [w[:scope], w[:done]] }
    assert_equal({ "Development" => 850.0, "Meeting" => 170.0 }, R.cost_by_type([{ type: "Meeting", hours: 2 }, { type: "Development", hours: 10 }], 85))
    assert_equal 8, R.weeks(MON + 2).length
    assert_equal MON, R.weeks(MON + 2).last
  end
end
