# frozen_string_literal: true

require_relative "test_helper"
require "open_project/planniq/critical_path"

class CriticalPathTest < Minitest::Test
  C = OpenProject::Planniq::CriticalPath

  def item(id, from, to) = C::Item.new(id:, start: Date.new(2026, 1, from), finish: Date.new(2026, 1, to))

  def test_a_chain_without_room_is_critical
    items = [item(1, 1, 5), item(2, 6, 10), item(3, 11, 15)]
    assert_equal [1, 2, 3], C.ids(items, [[1, 2], [2, 3]])
  end

  def test_a_side_branch_with_room_is_not
    items = [item(1, 1, 5), item(2, 6, 15), item(3, 6, 8), item(4, 16, 20)]
    assert_equal [1, 2, 4], C.ids(items, [[1, 2], [1, 3], [2, 4], [3, 4]])
  end

  def test_an_item_with_a_gap_before_the_next_has_room
    items = [item(1, 1, 3), item(2, 8, 10)]
    assert_equal [2], C.ids(items, [[1, 2]])
  end

  def test_an_item_that_is_already_too_late_counts
    items = [item(1, 1, 8), item(2, 6, 10)]
    assert_equal [1, 2], C.ids(items, [[1, 2]])
  end

  def test_an_item_without_links_is_critical_only_at_the_end
    assert_equal [2], C.ids([item(1, 1, 3), item(2, 1, 9)], [])
  end

  def test_a_loop_does_not_hang
    assert_kind_of Array, C.ids([item(1, 1, 3), item(2, 4, 6)], [[1, 2], [2, 1]])
  end

  def test_no_items_no_path
    assert_empty C.ids([], [])
  end
end
