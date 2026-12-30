# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/pi"

# Program increments (change trains-and-pi): iterations, load, slack by the real sprint end, the confidence vote and
# what a sprint change does.
class PiTest < Minitest::Test
  P = OpenProject::Planniq::Pi
  START = Date.new(2026, 10, 12) # Monday

  def its = P.iterations(START)

  def test_pi_26_4_has_five_iterations_and_the_ip
    assert_equal %w[I1 I2 I3 I4 I5 IP], its.map { |i| i[:name] }
    assert_equal [Date.new(2026, 10, 12), Date.new(2026, 10, 23)], its.first.values_at(:start, :finish)
    assert_equal [Date.new(2026, 10, 26), Date.new(2026, 11, 6)], its[1].values_at(:start, :finish)
    assert_equal Date.new(2027, 1, 8), its.last[:finish]
    assert its.last[:ip]
  end

  def test_a_date_falls_in_its_iteration
    assert_equal "I2", P.iteration_of(Date.new(2026, 11, 2), its)
    assert_equal "IP", P.iteration_of(Date.new(2026, 12, 28), its)
    assert_nil P.iteration_of(Date.new(2027, 2, 1), its)
  end

  def test_working_days
    assert_equal 5, P.working_days_between(Date.new(2026, 11, 13), Date.new(2026, 11, 20))
    assert_equal(-5, P.working_days_between(Date.new(2026, 11, 20), Date.new(2026, 11, 13)))
    assert_equal Date.new(2026, 11, 27), P.add_working_days(Date.new(2026, 11, 20), 5)
    assert_equal Date.new(2026, 11, 13), P.add_working_days(Date.new(2026, 11, 20), -5)
  end

  def test_slack_is_counted_against_the_providing_sprints_real_end
    assert_equal({ slack: 5, state: :planned }, P.slack(Date.new(2026, 11, 13), Date.new(2026, 11, 20)))
    assert_equal :tight, P.slack(Date.new(2026, 11, 19), Date.new(2026, 11, 20))[:state]
    assert_equal :late, P.slack(Date.new(2026, 11, 27), Date.new(2026, 11, 20))[:state]
  end

  def test_load_per_iteration_by_the_sprints_end
    sprints = [{ start: Date.new(2026, 10, 12), finish: Date.new(2026, 10, 23), planned: 27, capacity: 24 },
               { start: Date.new(2026, 10, 26), finish: Date.new(2026, 11, 6), planned: 20, capacity: 24 }]
    load = P.load(sprints, its)

    assert_equal({ planned: 27, capacity: 24, state: :over }, load["I1"])
    assert_equal :ok, load["I2"][:state]
    assert_equal 0, load["I3"][:capacity]
  end

  def test_the_fist_of_five
    vote = P.confidence([4, 4, 3, 9, 0])
    assert_equal 3.7, vote[:average]
    assert_equal 3, vote[:count]
    assert_equal 2, vote[:by_score][4]
    assert_nil P.confidence([])[:average]
  end

  def test_predictability_counts_the_scored_committed_objectives
    list = [{ committed: true, planned: 10, actual: 9 }, { committed: true, planned: 10, actual: 8 },
            { committed: true, planned: 10, actual: nil }, { committed: false, planned: 6, actual: 6 }]
    assert_equal 85, P.predictability(list)
    assert_nil P.predictability([{ committed: true, planned: 10, actual: nil }])
    assert_nil P.predictability([])
  end

  def test_a_sprint_change_shows_its_impact
    sprint = { start: Date.new(2026, 11, 9), finish: Date.new(2026, 11, 20), capacity: 30 }
    deps = [{ name: "D-3", needed_by: Date.new(2026, 11, 23) }, { name: "D-4", needed_by: Date.new(2026, 12, 7) }]
    out = P.change(sprint, kind: "extend", days: 5, pi_end: Date.new(2026, 11, 25), dependencies: deps)

    assert_equal Date.new(2026, 11, 27), out[:finish]
    assert out[:past_pi_end]
    refute out[:too_big]
    assert_equal ["D-3"], out[:late].map { |d| d[:name] }
    assert_equal 45, out[:capacity]

    moved = P.change(sprint, kind: "move", days: -2)
    assert_equal [Date.new(2026, 11, 5), Date.new(2026, 11, 18)], moved.values_at(:start, :finish)
    assert P.change(sprint, kind: "shorten", days: 7)[:too_big]
  end
end
