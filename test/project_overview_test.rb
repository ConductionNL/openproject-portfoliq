# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/life_cycle"
require "open_project/planniq/project_overview"

# A project's overview (change project-overview): phases per way of working, their dates, and the cards' groupings.
class ProjectOverviewTest < Minitest::Test
  L = OpenProject::Planniq::LifeCycle
  O = OpenProject::Planniq::ProjectOverview

  def test_phases_follow_the_way_of_working
    assert_equal %w[Initiating Planning Executing Closing], L.phases_for(:pm2)
    assert_equal %w[Initiating Planning Executing Closing], L.phases_for("pm2agile")
    assert_equal %w[Initiating Planning Executing Closing], L.phases_for("pmflex")
    assert_equal ["Pre-project", "Initiation stage", "Delivery stage", "Final delivery stage"], L.phases_for("prince2")
    assert_equal %w[Initiation Design Build Test Closing], L.phases_for(:waterfall)
    assert_empty L.phases_for(:scrum)
    assert_empty L.phases_for(nil)
  end

  def test_every_phase_has_a_gate_name
    (L::PM2 + L::STAGES).each { |name| refute_empty L::GATES[name].to_s, name }
  end

  def test_phases_spread_without_gaps_or_overlaps
    phases = L.spread(L::PM2, start: Date.new(2026, 1, 1), finish: Date.new(2026, 12, 31))

    assert_equal Date.new(2026, 1, 1), phases.first[1]
    assert_equal Date.new(2026, 12, 31), phases.last[2]
    phases.each_cons(2) { |(_, _, to), (_, from, _)| assert_equal to + 1, from }
    assert_empty L.spread(L::PM2, start: nil, finish: Date.new(2026, 1, 1))
  end

  def test_the_current_phase
    phases = [{ name: "Planning", start: Date.new(2026, 4, 1), finish: Date.new(2026, 6, 30) },
              { name: "Executing", start: Date.new(2026, 7, 1), finish: Date.new(2026, 12, 31) }]

    assert_equal "Executing", L.current(phases, today: Date.new(2026, 10, 14))[:name]
    assert_nil L.current(phases, today: Date.new(2027, 1, 2))
  end

  def test_work_items_by_status_open_first
    rows = [{ status: "New", closed: false }, { status: "Closed", closed: true }, { status: "In development", closed: false },
            { status: "In development", closed: false }, { status: "Closed", closed: true }, { status: "Closed", closed: true }]

    assert_equal [["In development", 2, false], ["New", 1, false], ["Closed", 3, true]], O.by_status(rows)
  end

  def test_activity_by_day_newest_first
    entries = [{ at: Time.utc(2026, 10, 13, 9), id: 1 }, { at: Time.utc(2026, 10, 14, 8), id: 2 }, { at: Time.utc(2026, 10, 14, 16), id: 3 }]

    assert_equal [[Date.new(2026, 10, 14), [3, 2]], [Date.new(2026, 10, 13), [1]]],
                 O.by_day(entries).map { |day, items| [day, items.map { |e| e[:id] }] }
  end
end
