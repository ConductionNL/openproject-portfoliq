# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/demo"
require "open_project/planniq/pi"

# The demo seed's fixtures and its plain rules (change demo-data). Seeding itself is checked on a running instance.
class DemoTest < Minitest::Test
  D = OpenProject::Planniq::Demo

  def test_both_organisations_load_with_parents_before_children
    D::ORGANISATIONS.each do |organisation|
      data = D.fixture(organisation)
      seen = []
      D.plan(data).each do |row|
        assert(row["parent"].nil? || seen.include?(row["parent"]), "#{organisation}: #{row['name']} comes before its parent")
        seen << row["id"]
      end
    end
  end

  def test_every_level_and_way_is_one_planniq_knows
    levels = OpenProject::Planniq::Hierarchy::LEVELS.map(&:to_s) + %w[program]
    ways = OpenProject::Planniq::WaysOfWorking::WAYS.map { |way| way.key.to_s }
    D::ORGANISATIONS.each do |organisation|
      D.fixture(organisation)["projects"].each do |row|
        assert_includes levels, row["level"], row["name"]
        assert(row["way"].nil? || ways.include?(row["way"]), "#{row['name']}: #{row['way']}")
      end
    end
  end

  def test_schleswig_holstein_is_the_twins
    data = D.fixture("schleswig_holstein")

    assert_equal ["Customer rollouts", "Product", "Digital Schleswig-Holstein", "Internal"], data["portfolios"].map { |p| p["name"] }
    team = data["projects"].find { |p| p["name"] == "Team Lyon" }
    assert_equal [61, 31, "scrum_team", "Olivia Brandt", "Product owner"], team.values_at("id", "parent", "level", "lead", "role")
  end

  def test_the_note_loses_its_member_count
    assert_equal "phase 1 report due 30 October", D.explanation("8 members · phase 1 report due 30 October")
    assert_equal "delivers Northwind rollout Lyon", D.explanation("4 people from 3 home teams · delivers Northwind rollout Lyon")
    assert_equal "value stream Digital workplace", D.explanation("value stream Digital workplace")
    assert_equal 8, D.members_wanted("8 members · x")
    assert_equal 3, D.members_wanted("value stream y")
  end

  def test_identifiers_are_plain
    assert_equal "netzausbau-nord", D.identifier("Netzausbau Nord")
    assert_equal "jana-kohler", D.identifier("Jana Köhler")
    assert_equal "northwind-rollout-lyon-phase-1", D.identifier("Northwind rollout Lyon, phase 1")
  end

  def test_every_wiki_page_has_its_file_and_the_guide_exists
    pages = YAML.safe_load_file(File.join(D::ROOT, "wiki.yml"))["pages"]

    assert_equal 30, pages.length
    pages.each { |page| assert File.exist?(File.join(D::ROOT, "wiki", page["file"])), page["file"] }
    assert File.exist?(File.join(D::ROOT, "wiki", D::GUIDE))
    assert_equal ["Meeting notes"], pages.filter_map { |page| page["parent"] }.uniq
  end

  def test_work_items_name_their_parents_and_projects
    D::ORGANISATIONS.each do |organisation|
      items = YAML.safe_load_file(File.join(D::ROOT, "work_items_#{organisation}.yml"))["work_items"]
      refs = items.map { |item| item["ref"] }
      items.each do |item|
        assert(item["parent"].nil? || refs.index(item["parent"]) < refs.index(item["ref"]), "#{item['ref']} comes before its parent")
        refute_empty item["project"].to_s, item["ref"]
        refute_includes item["project"], "·", item["ref"]
      end
    end
  end

  def test_sprints_run_in_two_week_cadence_around_today
    today = Date.new(2026, 11, 2) # a Monday
    assert_equal [Date.new(2026, 10, 26), Date.new(2026, 11, 6)], D.sprint_dates(21, running: 21, today:)
    assert_equal [Date.new(2026, 10, 12), Date.new(2026, 10, 23)], D.sprint_dates(20, running: 21, today:)
    assert_equal %w[completed active in_planning], [20, 21, 22].map { |n| D.sprint_status(n, 21) }
    assert_equal Date.new(2026, 11, 2), D.sprint_working_day(Date.new(2026, 10, 26), 6)
  end

  def test_the_sprints_fixture_has_one_running_sprint_per_team_and_known_projects
    teams = YAML.safe_load_file(File.join(D::ROOT, "sprints.yml"))["teams"]
    names = D.fixture("schleswig_holstein")["projects"].map { |p| p["name"] }

    teams.each do |team|
      assert_includes names, team["project"]
      assert_equal 1, team["sprints"].count { |s| s["number"] == team["running"] }, team["project"]
      assert(team["sprints"].all? { |s| s["goal"] }, team["project"])
    end
  end

  def test_every_demo_news_item_has_its_image_and_a_time
    news = YAML.safe_load_file(File.join(D::ROOT, "news.yml"))["news"]
    assert_equal 9, news.length
    news.each do |row|
      assert File.exist?(File.join(D::ROOT, "news", row["image"])), row["image"]
      assert_match(/\A\d\d:\d\d\z/, row["time"], row["title"])
      refute_empty row["image_alt"].to_s, row["title"]
    end
  end

  def test_the_pi_fixture_names_known_projects_and_features
    data = YAML.safe_load_file(File.join(D::ROOT, "pi.yml"))["trains"]
    names = %w[schleswig_holstein european_commission].flat_map { |o| D.fixture(o)["projects"].map { |p| p["name"] } }

    data.each do |train|
      assert_includes names, train["project"]
      subjects = train["features"].map { |f| f["subject"] }
      train["features"].each do |f|
        assert_includes names, f["team"], f["subject"]
        assert_includes subjects, f["after"], f["subject"] if f["after"]
      end
      (train["risks"] || []).each { |r| assert_includes OpenProject::Planniq::Pi::ROAM, r["roam"] }
    end
  end

  def test_the_guardrails_of_schleswig_holstein_add_up_to_its_lean_budget
    lean = YAML.safe_load_file(File.join(D::ROOT, "finances.yml"))["lean"]
    dsh = lean.find { |l| l["portfolio"] == "Digital Schleswig-Holstein" }

    assert_equal dsh["amount"], dsh["guardrails"].values.sum
    assert_equal ["Workplace solution train", "Citizen ART", "Grid ART"], dsh["guardrails"].keys, "a guardrail per train, not per value stream (ADR 0014)"
    lean.each { |l| assert_operator l["guardrails"].values.sum, :<=, l["amount"], l["portfolio"] }
  end
end
