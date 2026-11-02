# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/goals"

# Strategic goals (change goals): a key result's progress from its measure, a goal's from its key results.
class GoalsTest < Minitest::Test
  G = OpenProject::Planniq::Goals

  def test_a_key_result_follows_its_measure
    assert_equal 62, G.progress(0, 1240, 2000)
    assert_equal 100, G.progress(0, 2000, 2000)
    assert_equal 100, G.progress(0, 2500, 2000)
    assert_equal 0, G.progress(40, 30, 80)
    assert_equal 50, G.progress(40, 60, 80)
    assert_nil G.progress(0, nil, 10)
    assert_nil G.progress(5, 5, 5)
  end

  def test_a_goal_is_the_average_of_its_key_results
    assert_equal 81, G.goal_progress([62, 100])
    assert_equal 62, G.goal_progress([62, nil])
    assert_nil G.goal_progress([nil])
  end

  def test_the_ring_fills_as_far_as_the_progress
    full, rest = G.ring(100)
    assert_in_delta G::RING, full, 0.1
    assert_in_delta 0, rest, 0.1
    assert_equal G.ring(0).reverse.map(&:to_f), G.ring(0).reverse
  end

  def test_texts
    assert_equal "1,240 of 2,000", G.measure_text(1240, 2000)
    assert_equal "63 of 80 %", G.measure_text(63, 80, "%")
    assert_equal "2026 to 2027", G.horizon(Date.new(2026, 1, 1), Date.new(2027, 12, 31))
    assert_equal "2026", G.horizon(Date.new(2026, 1, 1), Date.new(2026, 12, 31))
  end
end
