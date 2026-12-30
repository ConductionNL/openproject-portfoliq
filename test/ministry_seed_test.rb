# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/ministry_seed"
require "open_project/planniq/hierarchy"
require "open_project/planniq/ways_of_working"

# The Ministry of Digital Affairs seed's fixture and plain rules (16 November 2026, ADR 0039). Seeding and the purge
# are checked on a running instance.
class MinistrySeedTest < Minitest::Test
  M = OpenProject::Planniq::MinistrySeed

  def test_dates_as_the_twin_writes_them
    assert_equal Date.new(2026, 11, 27), M.date("2026-11-27")
    assert_equal Date.new(2027, 9, 30), M.date("30 Sep 2027")
    assert_equal Date.new(2027, 12, 31), M.date("Dec 2027")
    assert_equal Date.new(2026, 12, 4), M.date("4 Dec")
    assert_equal Date.new(2027, 3, 2), M.date("2 Mar")
    assert_nil M.date("")
    assert_nil M.date(nil)
  end

  def test_points_are_the_twins
    # as pts() in op-twin.js gives them
    assert_equal [8, 2, 1], %w[US-1 T-12 F-1].map { |key| M.points(key) }
    assert(M.data["items"].keys.all? { |key| [1, 2, 3, 5, 8].include?(M.points(key)) })
  end

  def test_every_project_has_a_level_way_and_state_planniq_knows
    levels = OpenProject::Planniq::Hierarchy::LEVELS.map(&:to_s) + %w[portfolio]
    ways = OpenProject::Planniq::WaysOfWorking::WAYS.map { |way| way.key.to_s }
    M.projects.each do |row|
      assert_includes levels, M.level(row["kind"]), row["name"]
      assert_includes ways, M.way(row["way"]), row["name"]
      assert M.state(row["status"]), row["name"]
    end
  end

  def test_parents_come_first
    seen = []
    M.projects.each { |row| assert(row["parent"].nil? || seen.include?(row["parent"]), row["name"]); seen << row["id"] }
    seen = []
    M.items.each { |item| assert(item["parent"].nil? || seen.include?(item["parent"]), item["key"]); seen << item["key"] }
    assert_equal M.data["items"].length, M.items.length
  end

  def test_people_are_named_once
    assert_includes M.people, M::ME
    assert_equal M.people.uniq, M.people
  end

  def test_wiki_blocks_become_markdown
    text = M.markdown([["h", "Why"], ["p", "Text"], ["ul", %w[a b]], ["table", %w[A B], [%w[1 2]]], ["wi", "M-4"]], { "M-4" => 12 })
    assert_equal "## Why\n\nText\n\n- a\n- b\n\n| A | B |\n| --- | --- |\n| 1 | 2 |\n\n- M-4: #12", text
  end

  def test_team_roles
    assert_equal "Product owner", M.team_role("Product owner")
    assert_equal "Scrum master", M.team_role("Scrum master and developer")
    assert_equal "Member", M.team_role("Developer, migrations")
  end
end
