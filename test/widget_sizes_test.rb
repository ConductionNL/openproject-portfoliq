# frozen_string_literal: true

require_relative "test_helper"
require "open_project/planniq/widget_sizes"

class WidgetSizesTest < Minitest::Test
  S = OpenProject::Planniq::WidgetSizes

  def test_a_tab_is_a_page_of_its_own
    assert_equal "/finances", S.page("/finances")
    assert_equal "/finances?tab=dashboards", S.page("/finances", "dashboards")
  end

  def test_only_whole_numbers_within_the_limits_are_kept
    assert_equal({ "span" => 6, "height" => 320 }, S.clean("span" => "6", "height" => 320, "width" => "wide"))
    assert_empty S.clean("span" => 0, "height" => 9000, "colour" => 3)
  end

  def test_a_size_replaces_the_one_before
    assert_equal({ "a" => { "span" => 4 }, "b" => { "height" => 200 } },
                 S.merge({ "a" => { "span" => 2 }, "b" => { "height" => 200 } }, "a", { "span" => 4 }))
  end

  def test_an_empty_size_puts_the_widget_back
    assert_equal({ "b" => { "span" => 1 } }, S.merge({ "a" => { "span" => 2 }, "b" => { "span" => 1 } }, "a", {}))
  end

  def test_a_page_keeps_a_limited_number_of_widgets
    full = (1..S::KEYS_PER_PAGE).to_h { |n| ["w#{n}", { "span" => 1 }] }
    assert_equal full, S.merge(full, "one_more", { "span" => 2 })
  end
end
