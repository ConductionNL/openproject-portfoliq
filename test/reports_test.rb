# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/reports"

# Reports (change reports): finding dashboards, their tabs, cumulative flow, burn-up, cost by type, created against
# resolved and cycle time.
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

  # Reports opens on All, OpReports' first tab; earned value and the milestone trend sit on Projects.
  def test_the_tabs_follow_the_widgets
    layout = [{ "key" => "velocity" }, { "key" => "cumulative_flow" }, { "key" => "earned_value" }]
    assert_equal({ "agile" => 2, "projects" => 1 }, R.counts(layout))
    assert_equal %w[all projects work money hours agile risks delivery templates], R::TABS
    assert_equal "all", R.tab(nil, layout)
    assert_equal "money", R.tab("money", layout)
    assert_equal "all", R.tab("nope", [])
    assert_equal [{ "key" => "velocity", "size" => "half" }], R.normalise([{ "key" => "velocity", "size" => "x" }, { "key" => "nope" }, { key: "velocity" }])
  end

  def test_flow_bands_stack_with_the_first_status_at_the_bottom
    weeks = [{ week: MON, counts: { "New" => 2, "Done" => 2 } }, { week: MON + 7, counts: { "New" => 1, "Done" => 3 } }]
    bands = R.flow_bands(weeks, %w[Done New], width: 110, height: 100, left: 0, top: 0)
    assert_equal %w[Done New], bands.map { |b| b[:status] }
    assert_equal "0.0,50.0 100.0,25.0 100.0,100.0 0.0,100.0", bands.first[:points]
    assert_equal "0.0,0.0 100.0,0.0 100.0,25.0 0.0,50.0", bands.last[:points]
    assert_empty R.flow_bands(weeks.first(1), %w[Done New])
  end

  def test_created_against_resolved_per_week
    items = [{ created: MON, closed: MON + 8 }, { created: MON + 9, closed: nil }]
    assert_equal [[1, 0], [1, 1]], R.created_resolved(items, [MON, MON + 7]).map { |w| [w[:created], w[:resolved]] }
  end

  def test_cycle_time_counts_working_days_per_type
    assert_equal 5, R.working_days(MON, MON + 7)
    changes = [{ id: 1, at: MON, status: "In development", type: "Bug" }, { id: 1, at: MON + 7, status: "Closed", type: "Bug" },
               { id: 2, at: MON, status: "In development", type: "Task" }, { id: 2, at: MON + 1, status: "Closed", type: "Task" },
               { id: 3, at: MON, status: "New", type: "Task" }]
    assert_equal({ "Bug" => 5.0, "Task" => 1.0 }, R.cycle_times(changes, start: "In development", ends: ["Closed"]))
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
