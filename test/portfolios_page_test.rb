# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/portfolios_page"

# The portfolio backlog (change portfolios): the ways of working under an item, the items that start folded and the
# budget bar over an item and everything under it.
class PortfoliosPageTest < Minitest::Test
  P = OpenProject::Planniq::PortfoliosPage

  def rows
    [{ id: 31, group: "DSH", level: 0, way: "SAFe" },
     { id: 61, group: "DSH", level: 1, way: "Scrum" },
     { id: 62, group: "DSH", level: 1, way: "Scrum" },
     { id: 63, group: "DSH", level: 1, way: "Kanban" },
     { id: 41, group: "DSH", level: 0, way: "PM²-Agile" },
     { id: 50, group: "EC", level: 0, way: nil },
     { id: 51, group: "EC", level: 1, way: "PM²" }]
  end

  def test_an_item_shows_every_way_of_working_under_it
    ways = P.ways_below(rows)

    assert_equal %w[SAFe Scrum Kanban], ways[31]
    assert_equal ["PM²-Agile"], ways[41]
    assert_equal ["PM²"], ways[50]
  end

  def test_items_with_rows_under_them_start_folded
    assert_equal %w[r-31 r-50], P.folded(rows)
  end

  def test_the_budget_bar_adds_up_an_item_and_what_is_under_it
    money = P.money([31, 61, 62], { 31 => [100_000, 40_000], 62 => [50_000, 35_000] })

    assert_equal({ budget: 150_000.0, spent: 75_000.0, share: 50 }, money)
    assert_nil P.money([41], {})
    assert_equal 0, P.money([1], { 1 => [0, 0] })[:share]
  end
end
