# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/desk"

# The service desk (change service-desk): service levels, time left in working hours, the SLA state and the queues.
class DeskTest < Minitest::Test
  D = OpenProject::Planniq::Desk
  MONDAY = Time.utc(2026, 11, 2, 10) # Monday 10:00

  def test_service_levels_by_kind_and_priority
    assert_equal 4, D.sla_hours("incident", "High")
    assert_equal 16, D.sla_hours("incident", "Immediate"), "an unknown priority counts as Normal"
    assert_equal "incident", D.kind_of("Incident")
    assert_nil D.kind_of("Task")
  end

  def test_working_hours_skip_nights_and_weekends
    assert_equal Time.utc(2026, 11, 2, 14), D.add_working_hours(MONDAY, 4)
    assert_equal Time.utc(2026, 11, 3, 10), D.add_working_hours(MONDAY, 9), "7 today, 2 tomorrow"
    friday = Time.utc(2026, 11, 6, 16)
    assert_equal Time.utc(2026, 11, 9, 11), D.add_working_hours(friday, 4), "over the weekend"
    assert_equal Time.utc(2026, 11, 2, 9), D.add_working_hours(Time.utc(2026, 11, 2, 5), 1), "from before the day starts"
  end

  def test_hours_ago_go_back_over_nights_and_weekends
    assert_equal Time.utc(2026, 11, 2, 8), D.subtract_working_hours(MONDAY, 2)
    assert_equal Time.utc(2026, 10, 30, 16), D.subtract_working_hours(MONDAY, 3), "back to Friday"
    [-6, -0.5, 0.5, 1, 14].each { |left| assert_in_delta left, D.time_left(MONDAY, D.due_from_left(MONDAY, left)), 0.01 }
    night = Time.utc(2026, 11, 3, 3)
    assert_in_delta(-2, D.time_left(night, D.due_from_left(night, -2)), 0.01)
  end

  def test_time_left_counts_working_hours_both_ways
    assert_in_delta 9.0, D.time_left(MONDAY, Time.utc(2026, 11, 3, 10))
    assert_in_delta(-2.0, D.time_left(MONDAY, Time.utc(2026, 11, 2, 8)))
    assert_in_delta 1.0, D.time_left(Time.utc(2026, 11, 2, 5), Time.utc(2026, 11, 2, 9)), 0.01, "the night does not count"
  end

  def test_a_high_request_with_one_hour_left_is_at_risk_and_breached_once_passed
    assert_equal :at_risk, D.sla_state(1, D.sla_hours("incident", "High"))
    assert_equal :breached, D.sla_state(-0.5, 4)
    assert_equal :on_time, D.sla_state(3, 4)
    assert_equal :at_risk, D.sla_state(4, 16), "a quarter of a longer level"
    assert_equal [:left, "30 min"], D.left_words(0.5)
    assert_equal [:ago, "2 h"], D.left_words(-2)
  end

  def test_queues
    assert_equal %w[open unassigned at_risk], D.queues({ state: :at_risk, assignee_id: nil, kind: "access" }, 1)
    assert_equal %w[open mine breached approval], D.queues({ state: :breached, assignee_id: 1, kind: "change", approval: true }, 1)
    assert_includes D.queues({ state: :on_time, assignee_id: 2, kind: "idea" }, 1), "ideas"
  end
end
