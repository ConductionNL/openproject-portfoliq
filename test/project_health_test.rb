# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/project_health"
require "open_project/planniq/project_widgets"
require "yaml"

# Project health (OpProjectOverview): the plant's state from the project's status, overdue work, money, milestones and
# risks; and the widgets a person can add to a project's Overview.
class ProjectHealthTest < Minitest::Test
  H = OpenProject::Planniq::ProjectHealth
  W = OpenProject::Planniq::ProjectWidgets

  def test_a_project_on_course_thrives
    r = H.score(status: :on_track, open: 20, overdue: 0, budget: 100, forecast: 90, slipped: 0, high_risks: 0)
    assert_equal 100, r[:score]
    assert_equal :thriving, r[:state]
    assert_empty r[:factors]
  end

  def test_every_trouble_takes_its_share_and_the_plant_follows
    assert_equal :healthy, H.score(status: :at_risk, open: 10, overdue: 0)[:state]
    assert_equal :thirsty, H.score(status: :at_risk, open: 10, overdue: 3, slipped: 1)[:state]
    assert_equal :wilting, H.score(status: :off_track, open: 10, overdue: 3, slipped: 1)[:state]
    r = H.score(status: :off_track, open: 10, overdue: 6, budget: 100, forecast: 130, slipped: 3, high_risks: 3)
    assert_equal :withered, r[:state]
    assert_equal %i[status overdue money milestones risks], r[:factors].map(&:first).sort_by { |k| %i[status overdue money milestones risks].index(k) }
  end

  def test_the_states_from_high_to_low
    assert_equal %i[thriving healthy thirsty wilting withered], [90, 70, 50, 30, 10].map { |s| H.state(s) }
  end

  def test_every_project_widget_has_a_text_an_icon_and_a_view
    texts = YAML.load_file(File.expand_path("../config/locales/en.yml", __dir__)).dig("en", "planniq")
    require "open_project/planniq/home_icons"
    W::WIDGETS.each do |key, (category, size)|
      assert_includes W::CATEGORIES, category, key
      assert_includes W::SIZES, size, key
      assert texts.dig("home", "widgets", key, "name"), "name #{key}"
      assert OpenProject::Planniq::HomeIcons::ICONS.key?(key), "icon #{key}"
      view = key == "project_health" ? "../app/views/planniq/overviews/_health.html.erb" : "../app/views/planniq/home/widgets/_#{key}.html.erb"
      assert File.exist?(File.expand_path(view, __dir__)), "view #{key}"
    end
    W::CATEGORIES.each { |c| assert texts.dig("project_widgets", "categories", c), c }
    assert_equal W::DEFAULT, W.default_layout.map { |w| w["key"] }
    assert_equal %w[project_health risks], W.add([{ "key" => "project_health" }], %w[risks project_health nope]).map { |w| w["key"] }
  end

  def test_each_kind_of_project_offers_its_own_widgets
    portfolio = W.offered(kind: :portfolio)
    assert_includes portfolio, "lean_budget"
    refute_includes portfolio, "pi_objectives"
    refute_includes portfolio, "stages"
    assert_includes W.offered(kind: :train), "pi_planner"
    assert_includes W.offered(kind: :team), "burndown"
    refute_includes W.offered(kind: :team), "strategic_goals"
    staged = W.offered(kind: :project, staged: true, phased: true)
    assert_includes staged, "tolerances"
    assert_includes staged, "phases"
    refute_includes W.offered(kind: :project), "phases"
    %i[portfolio train team].each { |k| assert_empty W.start(kind: k) - W.offered(kind: k), k }
    assert_equal %w[project_health stages earned_value], W.start(kind: :project, staged: true)
    assert_equal W::DEFAULT, W.start(kind: :project)
    refute_includes W.by_category(W.offered(kind: :team)).keys, "portfolio"
  end

  def test_the_plant_is_named_after_what_the_page_is
    assert_equal %w[portfolio program train train team project project],
                 [:portfolio, :program, :release_train, :solution_train, :scrum_team, :project, nil].map { |k| W.noun(k) }
    titles = YAML.load_file(File.expand_path("../config/locales/en.yml", __dir__)).dig("en", "planniq", "project_widgets", "health", "titles")
    %w[portfolio program train team project].each { |n| assert_equal "#{n.capitalize} health", titles[n] }
  end

  # A widget from Add widget goes under all the others on a project's Overview too (16 November 2026, ADR 0039).
  def test_an_added_widget_goes_under_the_others
    keys = W::WIDGETS.keys.first(3)
    layout = W.add(W.add([{ "key" => keys[0], "size" => "half" }], [keys[1]]), [keys[2], keys[0]])
    assert_equal keys, layout.map { |w| w["key"] }
    assert_equal [0, 1, 2], layout.map { |w| w["tail"].to_i }
    assert_equal [keys[0], keys[1], keys[2]], W.normalise([layout[2], layout[1], layout[0]]).map { |w| w["key"] }
  end

  # The Delivery widgets only where the project menu has Delivery (16 November 2026, ADR 0039).
  def test_delivery_widgets_where_the_project_delivers
    assert_empty W.offered({ kind: :project }) & W::DELIVERY
    assert_equal W::DELIVERY, W.offered({ kind: :team, delivers: true }) & W::DELIVERY
    assert_equal %w[delivery_overview delivery_releases delivery_prs delivery_pipelines delivery_tests], W.by_category(W.offered({ kind: :project, delivers: true }))["delivery"]
  end

  # The Meetings calendar and Text on every project's Overview (16 November 2026, ADR 0039); the calendar on Home too.
  def test_meetings_calendar_and_text_on_every_overview
    %i[portfolio train team project simple].each do |kind|
      assert_equal [], %w[meetings_calendar custom_text] - W.by_category(W.offered({ kind: }))["collaborate"], kind
    end
    require "open_project/planniq/home"
    assert OpenProject::Planniq::Home::WIDGETS.key?("meetings_calendar")
  end
end
