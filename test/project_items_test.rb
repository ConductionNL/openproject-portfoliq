# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/project_items"

# A project's work items: what each pill shows, the groups, and a solution train's own level.
class ProjectItemsTest < Minitest::Test
  I = OpenProject::Planniq::ProjectItems

  def row(id, type: "Task", status: "New", closed: false, assignee_id: nil, due: nil, parent_id: nil)
    { id:, type:, subject: "Item #{id}", status:, closed:, assignee_id:, due:, parent_id: }
  end

  def test_the_pills_show_open_work
    rows = [row(1, assignee_id: 7), row(2, closed: true, assignee_id: 7), row(3, due: Date.new(2026, 11, 6)), row(4, due: Date.new(2026, 11, 20))]
    today = Date.new(2026, 11, 5)
    assert_equal [1, 3, 4], I.view(rows, "open", user_id: 7, today:).map { |r| r[:id] }
    assert_equal [1], I.view(rows, "mine", user_id: 7, today:).map { |r| r[:id] }
    assert_equal [3], I.view(rows, "due_this_week", user_id: 7, today:).map { |r| r[:id] }
  end

  def test_statuses_follow_the_order_and_others_come_last
    rows = [row(1, status: "Zebra"), row(2, status: "In review"), row(3, status: "New")]
    assert_equal ["New", "In review", "Zebra"], I.by_status(rows, order: ["New", "In development", "In review"]).map(&:first)
  end

  def test_a_capability_follows_its_epic
    rows = [row(1, type: "Epic"), row(2, type: "Epic"), row(3, type: "Capability", parent_id: 2), row(4, type: "Risk"), row(5, type: "Task")]
    train = I.train(rows)
    assert_equal [1, 2, 3], train[:epics].map { |r| r[:id] }
    assert_equal [0, 0, 1], train[:epics].map { |r| r[:depth] }
    assert_equal [4], train[:risks].map { |r| r[:id] }
  end

  def test_a_capability_without_an_epic_stays_in_the_list
    rows = [row(1, type: "Capability")]
    assert_equal [1], I.train(rows)[:epics].map { |r| r[:id] }
  end
end
