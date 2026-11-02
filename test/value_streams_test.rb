# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/project_rows"
require "open_project/planniq/value_streams"

# Value streams as labels (change value-streams): the label in a train's note, its key, and the note on Projects.
class ValueStreamsTest < Minitest::Test
  V = OpenProject::Planniq::ValueStreams
  R = OpenProject::Planniq::ProjectRows

  def test_the_label_comes_from_a_trains_note
    assert_equal "Digital workplace", V.from_note("value stream Digital workplace · 2 Scrum teams · PI 26.4")
    assert_equal "Health data for citizens", V.from_note("value stream Health data for citizens · guardrail € 8.6m")
    assert_equal "Corporate services", V.from_note("value stream Corporate services")
    assert_nil V.from_note("4 people from 3 home teams")
  end

  def test_its_views_are_the_portfolios_menu_items
    assert_equal :work_packages, V.menu_item("work_items")
    assert_equal :gantt, V.menu_item("roadmaps")
    assert_equal :overview, V.menu_item("nonsense")
    assert_equal V::TABS.sort, V::MENU.keys.sort
  end

  def test_keys_are_plain
    assert_equal "digital-workplace", V.key("Digital workplace")
    assert_equal "health-data-for-citizens", V.key("Health data for citizens")
  end

  def test_a_trains_note_names_its_value_stream
    entry = R::Entry.new(members: 3, explanation: "2 teams · PI 26.4", stream: "Digital workplace")
    assert_equal "3 members · value stream Digital workplace · 2 teams · PI 26.4", R.note(entry)

    told = R::Entry.new(members: 1, explanation: "value stream Digital workplace · 2 teams", stream: "Digital workplace")
    assert_equal "1 member · value stream Digital workplace · 2 teams", R.note(told)
  end
end
