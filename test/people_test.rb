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
    assert_equal({ "all" => 2, "team" => 1, "leads" => 1, "over" => 1 }, P.counts([jana, others]))
  end
end
