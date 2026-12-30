# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/moment_dates"

class MomentDatesTest < Minitest::Test
  def test_a_date_without_a_leading_zero_reaches_the_frontend
    assert_equal "D MMM YYYY", OpenProject::Planniq::MomentDates.turn("%-d MMM YYYY")
  end

  def test_other_formats_stay_as_they_are
    assert_equal "DD.MM.YYYY", OpenProject::Planniq::MomentDates.turn("DD.MM.YYYY")
    assert_nil OpenProject::Planniq::MomentDates.turn(nil)
  end
end
