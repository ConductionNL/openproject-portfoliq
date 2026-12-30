# frozen_string_literal: true

require_relative "test_helper"
require "open_project/planniq/item_keys"

class ItemKeysTest < Minitest::Test
  K = OpenProject::Planniq::ItemKeys

  def test_each_type_has_the_prefix_of_the_board
    assert_equal "G", K.prefix("Goal")
    assert_equal "REQ", K.prefix("Request")
    assert_equal "SD", K.prefix("Service request")
    # every work item has a letter (8 November 2026); a work package is a deliverable
    assert_equal "T", K.prefix("Task")
    assert_equal "DL", K.prefix("Deliverable")
    assert_nil K.prefix("Work package")
  end

  def test_the_formats_of_the_board
    assert_equal "G-1", K.format("G", 1)
    assert_equal "KR-4.1", K.format("KR", 1, head: 4)
    assert_equal "WP3.2", K.format("WP", 2, head: 3)
    assert_equal "CR-6", K.format("CR", 6)
  end

  def test_a_key_result_without_a_goal_still_has_a_number
    assert_equal "KR-7", K.format("KR", 7)
  end

  def test_the_next_number_follows_the_highest
    assert_equal 1, K.following([])
    assert_equal 13, K.following([12, nil, 3])
  end

  def test_a_prefix_is_a_few_capitals
    assert_match K::PREFIX_FORMAT, "AB"
    refute_match K::PREFIX_FORMAT, "toolong"
    refute_match K::PREFIX_FORMAT, "A1"
  end

  def test_what_looks_like_a_key
    assert K.key?("F-9")
    assert K.key?("kr-1.1")
    assert K.key?("WP1.1")
    refute K.key?("Keycloak")
    refute K.key?("release 16.5")
  end
end
