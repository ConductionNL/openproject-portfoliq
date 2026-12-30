# frozen_string_literal: true

require "test_helper"
require "ostruct"
require "open_project/planniq/earned_value"

# Earned value from a project's stages.
class EarnedValueTest < Minitest::Test
  E = OpenProject::Planniq::EarnedValue

  def stage(budget, actual, progress, from, to)
    OpenStruct.new(budget:, actual_cost: actual, progress:, starts_on: from && Date.parse(from), ends_on: to && Date.parse(to))
  end

  def test_figures_add_up_from_the_stages
    done = stage(100, 90, 100, "2026-01-01", "2026-02-01")
    half = stage(200, 80, 25, "2026-03-01", "2026-03-11")
    next_up = stage(100, nil, 0, "2026-06-01", "2026-07-01")
    ev = E.compute([done, half, next_up], today: Date.parse("2026-03-06"))
    assert_equal 400, ev[:bac]
    assert_equal 200, ev[:pv]
    assert_equal 150, ev[:ev]
    assert_equal 170, ev[:ac]
    assert_in_delta 0.75, ev[:spi]
    assert_in_delta 0.88, ev[:cpi], 0.01
    assert_equal(-50, ev[:sv])
    assert_equal(-20, ev[:cv])
    assert_in_delta 453, ev[:eac], 1
  end

  def test_nothing_spent_gives_no_index
    ev = E.compute([stage(100, nil, 0, "2026-06-01", "2026-07-01")], today: Date.parse("2026-03-06"))
    assert_nil ev[:spi]
    assert_nil ev[:cpi]
    assert_nil ev[:eac]
  end

  def test_a_stage_without_dates_or_budget_counts_for_nothing
    assert_equal 0, E.compute([stage(nil, nil, 0, nil, nil)], today: Date.parse("2026-03-06"))[:bac]
    assert_equal 0.0, E.share(stage(100, nil, 0, nil, nil), Date.parse("2026-03-06"))
  end
end
