# frozen_string_literal: true

require "test_helper"
require "date"
require "time"
require "open_project/planniq/widget_boards"

# The sprint board and the Meetings calendar made for a widget (16 November 2026, design-system ADR 0039).
class WidgetBoardsTest < Minitest::Test
  B = OpenProject::Planniq::WidgetBoards
  ORDER = ["New", "In development", "In review", "On hold", "Needs clarification", "Closed", "Done"].freeze

  def test_the_board_columns_as_on_boards_with_on_hold_in_development
    items = [{ status: "New", points: 3 }, { status: "On hold", points: 5 }, { status: "In development", points: 2 },
             { status: "Done", closed: true, points: 8 }]
    cols = B.sprint_columns(items, order: ORDER, done: "Done")
    assert_equal ["New", "In development", "In review", "Done"], cols.map { |c| c[:status] }
    assert_equal [3, 7, 0, 8], cols.map { |c| c[:points] }
    assert_equal [1, 2, 0, 1], cols.map { |c| c[:count] }
    assert B.on_hold?(cols[1][:items].first)
  end

  def test_other_statuses_take_their_place_and_closed_ones_come_last
    items = [{ status: "Needs clarification", points: 1 }, { status: "Closed", closed: true, points: 2 }, { status: "Rejected", closed: true }]
    cols = B.sprint_columns(items, order: ORDER, done: "Done")
    assert_equal ["New", "In development", "In review", "Needs clarification", "Done", "Closed", "Rejected"], cols.map { |c| c[:status] }
  end

  # The ministry works In progress: that is the working column, also when the instance still has In development.
  def test_the_working_column_is_the_one_the_sprint_uses
    # As the instance orders them: In progress is not one of Boards' columns, so it comes late.
    order = ["New", "In development", "In review", "On hold", "Done", "In progress"]
    cols = B.sprint_columns([{ status: "In progress", points: 3 }, { status: "Waiting", points: 2 }], order:, done: "Done")
    assert_equal ["New", "In progress", "In review", "Done"], cols.map { |c| c[:status] }
    assert_equal [0, 5, 0, 0], cols.map { |c| c[:points] }
    assert_equal ["New", "In progress", "In review", "Done"], B.sprint_columns([], order:, done: "Done").map { |c| c[:status] }
    assert_equal "In development", B.sprint_columns([{ status: "In development" }], order:, done: "Done")[1][:status]
  end

  def test_on_hold_is_its_own_column_without_a_development_column
    cols = B.sprint_columns([{ status: "On hold", points: 1 }], order: ["New", "On hold"], done: nil)
    assert_equal ["New", "On hold"], cols.map { |c| c[:status] }
  end

  def test_what_a_meeting_is_from_its_title
    assert_equal %i[planning review retrospective refinement other],
                 ["Sprint planning, Sprint 12", "Sprint review", "Retrospective", "Backlog refinement", "Steering committee"].map { |t| B.meeting_kind(t) }
  end

  def test_a_week_of_meetings_at_their_time
    mon = Date.new(2026, 11, 16)
    assert_equal mon, B.monday(Date.new(2026, 11, 19))
    assert_equal mon + 7, B.monday(Date.new(2026, 11, 22), 1)
    meetings = [{ title: "Sprint review", start: Time.new(2026, 11, 17, 13, 0), finish: Time.new(2026, 11, 17, 15, 0) },
                { title: "Early", start: Time.new(2026, 11, 18, 7, 0), finish: nil },
                { title: "Late", start: Time.new(2026, 11, 18, 18, 0), finish: Time.new(2026, 11, 18, 19, 0) },
                { title: "Saturday", start: Time.new(2026, 11, 21, 10, 0), finish: nil }]
    week = B.meeting_week(meetings, monday: mon, now: Time.new(2026, 11, 17, 11, 0))
    assert_equal 5, week.length
    assert_equal [false, true, false, false, false], week.map { |d| d[:today] }
    assert_equal 25.0, week[1][:now]
    review = week[1][:blocks].first
    assert_equal [:review, 50.0, 25.0], [review[:kind], review[:top], review[:height]]
    early, late = week[2][:blocks]
    assert_equal [0.0, 3.13], [early[:top], early[:height]]
    assert_equal 96.88, late[:top]
    assert_equal 3.13, late[:height]
    assert_equal 0, week.sum { |d| d[:blocks].count { |b| b[:meeting][:title] == "Saturday" } }
  end
end
