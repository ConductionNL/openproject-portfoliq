# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/decide"

# Decisions, intake and logs (change decisions-intake): the chain of approvers, WSJF, a risk's rating and the gate.
class DecideTest < Minitest::Test
  D = OpenProject::Planniq::Decide

  def chain
    [{ user_id: 1, position: 1, state: "approved" }, { user_id: 2, position: 2, state: "pending" }, { user_id: 3, position: 3, state: "pending" }]
  end

  def test_the_turn_goes_down_the_chain
    assert_equal 2, D.current(chain)[:user_id]
    assert_equal :pending, D.state(chain)
    assert_nil D.decide(chain, 3, "approved"), "not person 3's turn"
    assert_nil D.decide(chain, 2, "maybe")
  end

  def test_the_last_approval_approves_the_decision
    steps = D.decide(D.decide(chain, 2, "approved"), 3, "approved")
    assert_equal :approved, D.state(steps)
    assert_nil D.current(steps)
  end

  def test_ask_for_changes_or_reject_stops_the_chain
    assert_equal :changes, D.state(D.decide(chain, 2, "changes"))
    assert_equal :rejected, D.state(D.decide(chain, 2, "rejected"))
    assert_equal :pending, D.state([])
  end

  def test_wsjf
    assert_equal 4.3, D.wsjf(8, 3, 2, 3)
    assert_nil D.wsjf(8, 3, nil, 3)
    assert_nil D.wsjf(8, 3, 2, 0)
  end

  def test_risk_rating_and_heat_map
    assert_equal({ score: 20, level: :high }, D.rating(4, 5))
    assert_equal :medium, D.rating(2, 3)[:level]
    assert_equal :low, D.rating(1, 3)[:level]
    assert_equal({ [4, 5] => 2, [1, 1] => 1 }, D.heat_map([{ probability: 4, impact: 5 }, { probability: 4, impact: 5 }, { probability: 1, impact: 1 }, { probability: nil, impact: 2 }]))
  end

  def test_a_gate_moves_the_project_into_its_next_phase_today
    phases = [{ name: "Design", finish: Date.new(2026, 11, 20) }, { name: "Build", finish: Date.new(2027, 3, 1) }]
    out = D.through_gate(phases, 0, today: Date.new(2026, 11, 2))
    assert_equal Date.new(2026, 11, 1), out[:gate_finish]
    assert_equal Date.new(2026, 11, 2), out[:next_start]
    assert_nil D.through_gate(phases, 1)
  end
  def test_a_score_falls_in_one_of_three_bands
    decide = OpenProject::Planniq::Decide
    assert_equal %i[low low low medium high high], [nil, 1, 2, 3, 4, 5].map { |n| decide.band(n) }
  end

  def test_a_brief_comes_from_lines_of_the_description
    brief = OpenProject::Planniq::Decide.brief("Some text first.\nBecomes: Epic\nProblem: Staff search several archives\nNext: Score it")
    assert_equal "Epic", brief[:kind]
    assert_equal "Score it", brief[:next]
    assert_equal [["Problem", "Staff search several archives"]], brief[:rows]
    assert_empty OpenProject::Planniq::Decide.brief(nil)[:rows]
  end
end
