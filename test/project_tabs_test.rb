# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/project_tabs"

# The tabs of the Projects page (OpProjects): which tab opens, where a phased project stands, and risks highest first.
class ProjectTabsTest < Minitest::Test
  T = OpenProject::Planniq::ProjectTabs

  def test_an_unknown_tab_opens_all
    assert_equal "all", T.tab("nope")
    assert_equal "risks", T.tab("risks")
  end

  def test_a_phased_project_stands_in_its_current_phase
    phases = [{ name: "Initiating", start: Date.new(2026, 1, 1), finish: Date.new(2026, 3, 1), gate: "Ready for planning" },
              { name: "Executing", start: Date.new(2026, 3, 2), finish: Date.new(2026, 11, 30), gate: "Ready for closing" },
              { name: "Closing", start: Date.new(2026, 12, 1), finish: Date.new(2026, 12, 20), gate: nil }]
    place = T.place(phases, today: Date.new(2026, 11, 8))
    assert_equal ["Executing", 2, 3, "Ready for closing"], place.values_at(:phase, :at, :of, :gate)
    assert_equal "Initiating", T.place(phases, today: Date.new(2025, 6, 1))[:phase]
    assert_nil T.place([], today: Date.new(2026, 1, 1))
  end

  def test_risks_come_highest_first
    rows = [{ id: 3, score: 6 }, { id: 1, score: nil }, { id: 2, score: 20 }, { id: 4, score: 6 }]
    assert_equal [2, 3, 4, 1], T.by_rating(rows).map { |r| r[:id] }
  end
end
