# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/portfolios_page"

# Portfolios filter on value stream (OpPortfolios, 8 November 2026): a row takes the label of the item it sits under.
class PortfoliosStreamsTest < Minitest::Test
  P = OpenProject::Planniq::PortfoliosPage

  def rows
    [{ id: 1, level: 0, group: "A" }, { id: 2, level: 1, group: "A" }, { id: 3, level: 0, group: "A" },
     { id: 4, level: 0, group: "B" }, { id: 5, level: 1, group: "B" }]
  end

  def test_a_row_takes_the_label_of_the_item_above_it
    assert_equal({ 1 => "Citizen", 2 => "Citizen", 3 => nil, 4 => "Grid", 5 => "Grid" }, P.streams_of(rows, { 1 => "Citizen", 4 => "Grid" }))
  end
end
