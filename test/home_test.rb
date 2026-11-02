# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/home"

# Home as a personal grid of widgets (change home): role starts, Simple mode and the rules of a stored layout.
class HomeTest < Minitest::Test
  H = OpenProject::Planniq::Home

  def test_every_start_names_known_widgets
    H::ROLE_STARTS.each_value { |keys| keys.each { |key| assert H::WIDGETS.key?(key), key } }
    H::SIMPLE.each { |key| assert H::WIDGETS.key?(key), key }
  end

  def test_the_role_decides_the_start
    assert_equal :product_owner, H.role_key(["Member", "Product owner"])
    assert_equal :program_manager, H.role_key(["Release train engineer", "Product owner"])
    assert_equal :portfolio_manager, H.role_key(["Solution train engineer"])
    assert_equal :member, H.role_key([])
    assert_equal "current_sprint", H.default_layout(:product_owner).first["key"]
  end

  def test_simple_mode_has_work_hours_and_projects
    assert_equal %w[assigned time_week projects], H.simple_layout.map { |w| w["key"] }
    assert_equal %w[full half half], H.simple_layout.map { |w| w["size"] }
  end

  def test_a_stored_layout_is_cleaned
    layout = [{ "key" => "due_week", "size" => "full" }, { "key" => "nope" }, { key: "due_week" }, { "key" => "assigned", "size" => "huge" }]
    assert_equal [{ "key" => "due_week", "size" => "full" }, { "key" => "assigned", "size" => "third" }], H.normalise(layout)
  end

  def test_the_member_start_is_three_to_a_row_as_on_the_board
    assert(H.default_layout(:member).all? { |w| w["size"] == "third" })
    assert_equal %w[assigned due_week projects time_week today_tomorrow news welcome files mail], H.default_layout(:member).map { |w| w["key"] }
  end

  def test_add_puts_new_widgets_on_top_once
    layout = H.add([{ "key" => "assigned", "size" => "half" }], %w[news assigned unknown news])
    assert_equal %w[news assigned], layout.map { |w| w["key"] }
    assert_equal %w[news], H.remove(layout, "assigned").map { |w| w["key"] }
  end

  def test_resize_goes_round
    assert_equal "half", H.next_size("third")
    assert_equal "third", H.next_size("full")
    assert_equal "half", H.next_size("odd")
  end

  def test_categories_keep_the_catalogue_order
    groups = H.by_category
    assert_equal H::CATEGORIES, groups.keys
    assert_equal %w[files mail], groups["nextcloud"]
  end

  def test_greeting_and_week
    assert_equal %i[morning afternoon evening], [8, 13, 20].map { |h| H.greeting(h) }
    assert_equal [Date.new(2026, 10, 12), Date.new(2026, 10, 16)], H.week(Date.new(2026, 10, 14)).values_at(0, -1)
  end
end
