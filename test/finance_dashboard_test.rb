# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/finance_dashboard"

# The sums of the Dashboards tab on Finances.
class FinanceDashboardTest < Minitest::Test
  F = OpenProject::Planniq::FinanceDashboard

  def entry(on, cost, label = "x") = { on: Date.parse(on), cost:, label: }

  def test_the_months_end_with_this_one
    assert_equal [Date.new(2026, 9, 1), Date.new(2026, 10, 1), Date.new(2026, 11, 1)], F.months(Date.new(2026, 11, 5), 3)
  end

  def test_a_month_adds_up_its_entries
    months = F.months(Date.new(2026, 11, 5), 2)
    assert_equal [[months[0], 30.0], [months[1], 5.0]], F.per_month([entry("2026-10-01", 10), entry("2026-10-31", 20), entry("2026-11-02", 5), entry("2026-09-30", 99)], months)
  end

  def test_the_burn_up_starts_with_what_came_before
    months = F.months(Date.new(2026, 11, 5), 2)
    assert_equal [109.0, 114.0], F.burn_up([entry("2026-10-01", 10), entry("2026-11-02", 5), entry("2026-09-30", 99)], months).map(&:last)
  end

  def test_health_shows_the_fullest_first_and_skips_lines_without_a_budget
    lines = [{ name: "a", budget: 100, spent: 50, forecast: 80 }, { name: "b", budget: 100, spent: 90, forecast: 110 }, { name: "c", budget: 0, spent: 5, forecast: 5 }]
    health = F.health(lines)
    assert_equal %w[b a], health.map { |l| l[:name] }
    assert_equal 110, health.first[:forecast_share]
    assert_equal 90, health.first[:used]
  end

  def test_an_alert_starts_at_the_threshold
    lines = [{ name: "a", budget: 100, spent: 50, forecast: 100 }, { name: "b", budget: 100, spent: 90, forecast: 99 }]
    assert_equal %w[a], F.alerts(lines, 100).map { |l| l[:name] }
  end

  def test_lean_and_fixed_do_not_mix
    lines = [{ funding: :share, budget: 10, spent: 1, forecast: 2 }, { funding: :cost, budget: 0, spent: 3, forecast: 3 }, { funding: :fixed, budget: 20, spent: 5, forecast: 6 }]
    split = F.split(lines)
    assert_equal 10, split[:lean][:budget]
    assert_equal 4, split[:lean][:spent]
    assert_equal 20, split[:fixed][:budget]
  end

  def test_teams_are_the_ones_with_costs
    lines = [{ name: "a", kind: :scrum_team, spent: 5 }, { name: "b", kind: :project, spent: 9 }, { name: "c", kind: :kanban_team, spent: 7 }, { name: "d", kind: :scrum_team, spent: 0 }]
    assert_equal %w[c a], F.teams(lines).map { |l| l[:name] }
  end

  def test_top_adds_up_by_label
    assert_equal [["a", 30.0]], F.top([entry("2026-10-01", 10, "a"), entry("2026-10-02", 20, "a"), entry("2026-10-03", 5, "b")], 1)
  end
end
