# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/agile"

# Boards, backlogs, sprints and team pages (change boards-backlogs-teams): WIP limits, swimlanes, filters, sprint
# days, burndown, velocity and Split.
class AgileTest < Minitest::Test
  A = OpenProject::Planniq::Agile
  TODAY = Date.new(2026, 10, 14) # a Wednesday

  def cards
    [{ id: 1, subject: "SSO", type: "Feature", status: "In development", project_name: "Northwind rollout Lyon", team: "Team Lyon",
       portfolio: "Customer rollouts", assignee_name: "Tom Achterberg", due: Date.new(2026, 10, 13) },
     { id: 2, subject: "Gantt PDF", type: "Bug", status: "In development", project_name: "Northwind rollout Lyon", team: "Team Lyon",
       portfolio: "Customer rollouts", assignee_name: "Priya Raman", due: Date.new(2026, 10, 20) },
     { id: 3, subject: "Board counts", type: "Feature", status: "New", project_name: "OpenProject core", team: "Team Core",
       assignee_name: "Priya Raman" },
     { id: 4, subject: "Folder link", type: "Bug", status: "On hold", project_name: "Northwind rollout Lyon", team: nil,
       portfolio: "Customer rollouts" },
     { id: 5, subject: "Release notes", type: "Task", status: "In development", project_name: "OpenProject core", team: "Team Core",
       assignee_name: "Tom Achterberg", due: Date.new(2026, 10, 1), closed: true }]
  end

  def test_wip_state_is_amber_at_the_limit_and_red_over_it
    assert_equal :none, A.wip_state(5, nil)
    assert_equal :under, A.wip_state(1, 2)
    assert_equal :at, A.wip_state(2, 2)
    assert_equal :over, A.wip_state(3, 2)
  end

  def test_columns_follow_the_status_order_with_counts_and_limits
    statuses = A.statuses_of(cards, order: ["New", "In development", "In review", "On hold"])
    assert_equal ["New", "In development", "On hold"], statuses

    columns = A.columns(cards, statuses:, limits: { "In development" => 2 })
    assert_equal [1, 3, 1], columns.map { |c| c[:count] }
    assert_equal %i[none over none], columns.map { |c| c[:wip] }
  end

  def test_swimlanes_by_team_give_each_team_a_lane_with_its_counts_per_status
    lanes = A.lanes(cards, by: "team")

    assert_equal ["Team Core", "Team Lyon", nil], lanes.map { |l| l[:title] }
    assert_equal({ "New" => 1, "In development" => 1 }, lanes.first[:counts])
    assert_equal "unset", lanes.last[:key]
  end

  def test_swimlanes_none_and_unknown_are_one_lane
    assert_equal 1, A.lanes(cards, by: "none").length
    assert_equal 5, A.lanes(cards, by: "colour").first[:count]
  end

  def test_on_hold_and_overdue_are_filters
    assert_equal [4], A.filter(cards, "on_hold").map(&:id)
    assert_equal [1], A.filter(cards, "overdue", today: TODAY).map(&:id)
    assert_equal 5, A.filter(cards, "anything").length
  end

  def test_sprint_day_counts_working_days
    assert_equal [3, 10], A.sprint_day(Date.new(2026, 10, 12), Date.new(2026, 10, 23), today: TODAY)
    assert_equal [0, 10], A.sprint_day(Date.new(2026, 10, 12), Date.new(2026, 10, 23), today: Date.new(2026, 10, 1))
    assert_equal [10, 10], A.sprint_day(Date.new(2026, 10, 12), Date.new(2026, 10, 23), today: Date.new(2026, 11, 1))
    assert_equal [0, 0], A.sprint_day(nil, nil)
  end

  def test_burndown_counts_points_left_per_day_until_today
    items = [{ points: 8, closed_on: Date.new(2026, 10, 13) }, { points: 5, closed_on: nil }, { points: 3, closed_on: Date.new(2026, 10, 14) }]
    line = A.burndown(items, start: Date.new(2026, 10, 12), finish: Date.new(2026, 10, 23), today: TODAY)

    assert_equal [16, 8, 5], line.map(&:last)
  end

  def test_ideal_goes_from_all_points_to_none
    ideal = A.ideal(18, start: Date.new(2026, 10, 12), finish: Date.new(2026, 10, 23))

    assert_equal 10, ideal.length
    assert_equal [18.0, 0.0], [ideal.first.last, ideal.last.last]
  end

  def test_polyline_maps_values_on_the_chart
    assert_equal "20,20 680,160", A.polyline([10, 0], n: 2, max: 10)
    assert_equal "", A.polyline([], n: 10, max: 10)
  end

  def test_velocity_is_the_average_of_the_last_four
    assert_equal 17, A.velocity([10, 15, 18, 16, 17])
    assert_nil A.velocity([])
  end

  def test_sprint_points_and_carry_over
    assert_equal({ planned: 19, done: 8, carry: 11 }, A.sprint_points([{ points: 8, closed: true }, { points: 11, closed: false }]))
  end

  def test_load_against_capacity
    assert_equal :over, A.load_state(27, 24)
    assert_equal :ok, A.load_state(19, 24)
    assert_equal :none, A.load_state(19, nil)
  end

  def test_split_keeps_every_point
    assert_equal [5, 4, 4], A.split_points(13, 3)
    assert_equal [1, 1], A.split_points(2, 1)
    assert_equal 2, A.stories_needed(13)
    assert_equal 3, A.stories_needed(20)
  end

  def test_events_of_a_running_sprint
    events = A.events(sprint_finish: Date.new(2026, 10, 23), next_start: Date.new(2026, 10, 26), today: TODAY)

    assert_equal %i[daily review retrospective planning], events.map { |e| e[:title] }
    assert_empty A.events(sprint_finish: Date.new(2026, 10, 1), today: TODAY)
  end

  def test_a_sprint_goal_can_be_partly_met
    agile = OpenProject::Planniq::Agile
    assert_nil agile.goal_state(nil, false)
    assert_equal :met, agile.goal_state(true, false)
    assert_equal :not_met, agile.goal_state(false, false)
    assert_equal :partly, agile.goal_state(false, true)
  end

  def test_days_away_count_working_days_inside_the_sprint
    agile = OpenProject::Planniq::Agile
    start = Date.new(2026, 11, 9)
    finish = Date.new(2026, 11, 20)
    assert_equal 5, agile.days_away(Date.new(2026, 11, 2), Date.new(2026, 11, 13), start, finish)
    assert_equal 0, agile.days_away(Date.new(2026, 11, 14), Date.new(2026, 11, 15), start, finish)
    assert_equal 0, agile.days_away(Date.new(2026, 12, 1), Date.new(2026, 12, 4), start, finish)
  end

  def test_a_meeting_is_a_sprint_event_by_its_title
    agile = OpenProject::Planniq::Agile
    assert_equal :daily, agile.event_of("Daily Scrum")
    assert_equal :review, agile.event_of("Sprint review")
    assert_equal :retrospective, agile.event_of("Retrospective")
    assert_equal :planning, agile.event_of("Sprint planning")
    assert_nil agile.event_of("Steering committee")
  end

  def test_refinement_knows_what_an_item_still_needs
    agile = OpenProject::Planniq::Agile
    assert_equal :estimate, agile.refine(points: nil, ready: true)
    assert_equal :split, agile.refine(points: 13, ready: true)
    assert_equal :ready, agile.refine(points: 5, ready: false)
    assert_nil agile.refine(points: 5, ready: true)
    assert_equal :refinement, agile.event_of("Refinement")
  end
end
