# frozen_string_literal: true

require_relative "test_helper"
require "open_project/planniq/simulation"

class SimulationTest < Minitest::Test
  S = OpenProject::Planniq::Simulation

  def scenario
    { "key" => "x", "method" => "M", "way" => "pm2", "title" => "T", "length" => 20,
      "events" => [{ "key" => "e1", "day" => 5, "kind" => "risk", "choices" => [{ "key" => "a", "points" => 10 }, { "key" => "b", "points" => 0 }] }],
      "checks" => [{ "key" => "c1", "day" => 4, "fact" => "risks", "op" => ">=", "value" => 3, "points" => 20 },
                   { "key" => "c2", "day" => 15, "fact" => "overdue_open", "op" => "<=", "value" => 0, "points" => 10 }] }
  end

  def test_every_scenario_can_be_played
    refute_empty S.scenarios
    S.scenarios.each { |s| assert_empty S.problems(s), s["key"] }
  end

  def test_the_keys_are_unique_and_named_after_their_file
    keys = S.scenarios.map { |s| s["key"] }
    assert_equal keys.uniq, keys
    assert_equal Dir[File.join(S::DIR, "*.yml")].map { |p| File.basename(p, ".yml") }.sort, keys.sort
  end

  def test_a_scenario_with_a_mistake_says_so
    broken = scenario.merge("checks" => [{ "key" => "k", "day" => 99, "fact" => "nonsense", "op" => "~" }])
    assert_equal 3, S.problems(broken).length
  end

  def test_what_falls_due_starts_after_the_old_day_and_includes_the_new
    assert_equal ["e1"], S.due(scenario["events"], 4, 5).map { |e| e["key"] }
    assert_empty S.due(scenario["events"], 5, 9)
  end

  def test_a_check_compares_a_fact
    check = scenario["checks"].first
    assert S.passed?(check, "risks" => 3)
    refute S.passed?(check, "risks" => 2)
    refute S.passed?(check, {})
  end

  def test_an_event_waits_until_it_is_answered
    assert_empty S.waiting(scenario, 4, {})
    assert_equal ["e1"], S.waiting(scenario, 5, {}).map { |e| e["key"] }
    assert_empty S.waiting(scenario, 5, { "e1" => "a" })
  end

  def test_the_score_counts_checks_and_choices
    result = S.score(scenario, { "c1" => { "passed" => true }, "c2" => { "passed" => false } }, { "e1" => "b" })
    assert_equal({ points: 20, of: 40, percent: 50 }, result)
  end

  def test_nothing_played_is_nothing_scored
    assert_equal 0, S.score(scenario, {}, {})[:points]
  end

  def test_upcoming_is_what_is_still_to_come
    assert_equal ["c2"], S.upcoming(scenario, 4).map { |c| c["key"] }
  end

  def test_coverage_says_per_method_what_is_measured
    rows = S.coverage.fetch("PM²")
    assert rows.any? { |r| r["element"] == "Risk management" && r["checked"] }
  end

  def test_every_scenario_plays_a_way_planniq_knows
    ways = OpenProject::Planniq::WaysOfWorking::WAYS.map { |way| way.key.to_s }
    S.scenarios.each { |s| assert_includes ways, s["way"], s["key"] }
  end

  def test_every_big_method_has_a_simulation
    assert_empty ["PM²", "Scrum", "PRINCE2", "PMBOK (predictive)", "PMflex"] - S.scenarios.map { |s| s["method"] }
  end

  def test_the_server_is_off_unless_it_is_asked_for
    refute S.server?
  end
end
