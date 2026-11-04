# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/people"

# People (change people-and-account): search, leads, allocation and filters.
class PeopleTest < Minitest::Test
  P = OpenProject::Planniq::People

  def jana
    { name: "Jana Köhler", login: "jana.kohler", home: "Field and data", team: "Team Core", allocated: 125,
      roles: [{ role: "Project manager", project: "Netzausbau Nord" }, { role: "Member", project: "Website relaunch Kiel" }] }
  end

  def test_find_a_colleague
    assert P.matches?(jana, "Jana")
    assert P.matches?(jana, "kohler"), "without the accent"
    assert P.matches?(jana, "köhler netzausbau")
    assert P.matches?(jana, "  ")
    refute P.matches?(jana, "Jana Lyon")
  end

  def test_leads_allocation_and_filters
    assert P.leads?(jana[:roles])
    refute P.leads?([{ role: "Developer", project: "Team Lyon" }])
    assert_equal 125, P.allocated([{ capacity: 32, allocated: 40 }, { capacity: 40, allocated: 50 }])
    assert_nil P.allocated([{ capacity: 0, allocated: 4 }])
    others = { name: "Priya Raman", roles: [{ role: "Developer", project: "Team Lyon" }], allocated: 100 }
    assert_equal({ "all" => 2, "team" => 1, "leads" => 1, "over" => 1, "external" => 0 }, P.counts([jana, others]))
  end

  def test_role_chips_take_the_colour_of_where_the_role_is_held
    assert_equal "stream", P.role_group(:portfolio)
    assert_equal "train", P.role_group("release_train")
    assert_equal "team", P.role_group(:kanban_team)
    assert_equal "project", P.role_group(:program)
    assert_equal "project", P.role_group(nil)
  end

  def test_cost_this_quarter
    assert_equal Date.new(2026, 10, 1)..Date.new(2026, 12, 31), P.quarter(Date.new(2026, 11, 2))
    assert_equal "Q4", P.quarter_name(Date.new(2026, 11, 2))
    assert_equal "Q1", P.quarter_name(Date.new(2026, 3, 31))
    assert_equal 42_300, P.cost(90, 470)
    assert_nil P.cost(nil, 470)
    assert_nil P.cost(90, 0)
    assert_equal "U-105", P.id_label(105)
    assert_equal "€ 33.4k", P.money(33_440)
    assert_equal "€ 42k", P.money(42_010)
    assert_equal "€ 1,234.5k", P.money(1_234_500)
    assert_equal "€ 950", P.money(950)
    assert_equal "–", P.money(nil)
  end
end
