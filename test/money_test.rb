# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/money"

# Money and time (change money-and-time): forecast and state, earned value, guardrails and shares.
class MoneyTest < Minitest::Test
  M = OpenProject::Planniq::Money

  def test_forecast_and_state
    assert_equal 431_000.0, M.forecast(380_000, 600, 85)
    assert_equal :red, M.state(431_000, 400_000)
    assert_equal :amber, M.state(380_000, 400_000)
    assert_equal :ok, M.state(200_000, 400_000)
    assert_equal :none, M.state(10, 0)
  end

  def test_earned_value
    ev = M.earned_value(budget: 100_000, start: Date.new(2026, 1, 1), finish: Date.new(2026, 12, 31), progress: 40, spent: 50_000,
                        today: Date.new(2026, 7, 2))
    assert_in_delta 50_000, ev[:pv], 200
    assert_equal 40_000.0, ev[:ev]
    assert_equal 0.8, ev[:spi]
    assert_equal 0.8, ev[:cpi]
    assert_nil M.earned_value(budget: 1, start: nil, finish: nil, progress: nil, spent: 0)[:spi]
  end

  def test_guardrails_add_up_to_the_lean_budget
    g = M.guardrails(1_000_000, { "Digital workplace" => 330_000, "Citizen services" => 420_000, "Grid and infrastructure" => 250_000 })
    assert_equal 1_000_000.0, g[:rows].sum { |r| r[:amount] }
    assert_equal 0.0, g[:rest]
    assert_equal [33, 42, 25], g[:rows].map { |r| r[:share] }
    assert_equal 5_400_000.0, M.guardrails(40_000_000, { "A" => 14_800_000, "B" => 11_200_000, "C" => 8_600_000 })[:rest]
  end

  def test_shares_costs_and_amounts
    assert_equal 231_000.0, M.share(330_000, 70)
    assert_equal 5100.0, M.cost(60, 85)
    assert_equal "€ 1.2m", M.amount(1_200_000)
    assert_equal "€ 330k", M.amount(330_000)
    assert_equal "€ 236.9k", M.amount(236_900)
    assert_equal "€ 950", M.amount(950)
  end
end
