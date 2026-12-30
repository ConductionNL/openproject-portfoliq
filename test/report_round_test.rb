# frozen_string_literal: true

require_relative "test_helper"
require "open_project/planniq/report_round"

class ReportRoundTest < Minitest::Test
  R = OpenProject::Planniq::ReportRound
  MONDAY = Date.new(2026, 11, 9)

  def test_weekly_goes_on_monday
    assert R.due?("weekly", MONDAY)
    refute R.due?("weekly", MONDAY + 1)
  end

  def test_monthly_goes_on_the_first
    assert R.due?("monthly", Date.new(2026, 12, 1))
    refute R.due?("monthly", MONDAY)
  end

  def test_no_schedule_never_goes
    refute R.due?("", MONDAY)
    refute R.due?(nil, Date.new(2026, 12, 1))
  end

  def test_it_goes_once_a_day
    refute R.due?("weekly", MONDAY, MONDAY)
    assert R.due?("weekly", MONDAY, MONDAY - 7)
  end
end
