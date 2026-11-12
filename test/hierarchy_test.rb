# frozen_string_literal: true

require "test_helper"
require "yaml"

# The rules of ADR 0017 for every pair of parent and child kind, and what New project makes of a choice and a way.
class HierarchyTest < Minitest::Test
  H = OpenProject::Planniq::Hierarchy
  W = OpenProject::Planniq::WaysOfWorking
  KINDS = [nil, :portfolio, :program, *H::LEVELS].freeze

  def test_teams_stand_alone_or_sit_under_a_release_train
    KINDS.each do |parent|
      ok = parent.nil? || parent == :release_train
      assert_equal ok, H.error(kind: :scrum_team, parent:).nil?, "scrum team under #{parent.inspect}"
    end
  end

  def test_a_project_never_sits_under_a_train_or_a_team
    %i[solution_train release_train scrum_team subproject].each do |parent|
      assert_equal :project_parent, H.error(kind: :project, parent:), parent.inspect
    end
    [nil, :portfolio, :program, :project].each { |parent| assert_nil H.error(kind: :project, parent:), parent.inspect }
  end

  def test_a_subproject_needs_a_project
    assert_nil H.error(kind: :subproject, parent: :project)
    assert_equal :subproject_parent, H.error(kind: :subproject, parent: nil)
    assert_equal :subproject_parent, H.error(kind: :subproject, parent: :portfolio)
  end

  def test_trains_sit_under_portfolios_and_programs
    assert_nil H.error(kind: :release_train, parent: :portfolio)
    assert_nil H.error(kind: :release_train, parent: :solution_train)
    assert_equal :release_train_parent, H.error(kind: :release_train, parent: :project)
    assert_nil H.error(kind: :solution_train, parent: :program)
    assert_equal :solution_train_parent, H.error(kind: :solution_train, parent: nil)
  end

  def test_portfolios_programs_and_unknown_workspaces_are_left_to_openproject
    assert_nil H.error(kind: :portfolio, parent: :project)
    assert_nil H.error(kind: :program, parent: nil)
    assert_nil H.error(kind: nil, parent: :scrum_team)
  end

  def test_every_rule_has_a_message
    messages = YAML.load_file(File.expand_path("../config/locales/en.yml", __dir__)).dig("en", "planniq", "hierarchy")
    H::PARENTS.each_key { |kind| refute_empty messages["#{kind}_parent"].to_s, kind }
  end

  def test_the_ways_follow_the_choice_as_the_twin_draws_it
    assert_equal %w[SAFe], W.for_choice(:portfolio).map(&:label).first(1)
    assert_equal ["Waterfall", "PRINCE2", "PMBOK (predictive)", "PM²", "PMflex", "Agifall", "PM²-Agile"], W.for_choice(:project).map(&:label)
    assert_equal %w[Scrum Kanban PM²-Agile], W.for_choice(:team).map(&:label)
    assert_equal ["Waterfall", "PRINCE2", "PMBOK (predictive)", "PM²", "PMflex", "Agifall", "Agile release train"], W.for_choice(:subproject).map(&:label)
    assert_equal :scrum, W.default_for(:team).key
  end

  def test_a_choice_and_a_way_make_a_workspace_type_and_a_level
    assert_equal ["program", nil], W.result(choice: :portfolio, way: :classic, portfolio_level: :program)
    assert_equal ["project", :solution_train], W.result(choice: :portfolio, way: :safe, portfolio_level: :solution_train)
    assert_equal ["project", :scrum_team], W.result(choice: :team, way: :kanban)
    assert_equal ["project", :scrum_team], W.result(choice: :team, way: :pm2agile)
    assert_equal %i[scrum kanban pm2agile], W.for_choice(:team).map(&:key)
    assert_equal :scrum, W.default_for(:team).key
    assert_equal ["project", :release_train], W.result(choice: :subproject, way: :art)
    assert_equal ["project", :subproject], W.result(choice: :subproject, way: :pm2)
    assert_equal ["project", :project], W.result(choice: :project, way: :waterfall)
    assert_raises(ArgumentError) { W.result(choice: :portfolio, way: :safe, portfolio_level: :value_stream) }
  end

  def test_every_way_switches_on_known_openproject_modules
    known = %w[work_package_tracking gantt calendar_view board_view backlogs budgets costs meetings wiki news documents
               team_planner_view]
    W::WAYS.each do |way|
      refute_empty way.modules, way.key
      assert_empty way.modules - known, way.key
      refute_empty way.summary, way.key
    end
  end

  def test_a_way_has_the_same_colour_classes_everywhere
    assert_equal %w[planniq-way planniq-way--agile planniq-way--safe], W.css_classes("SAFe")
    assert_equal %w[planniq-way planniq-way--agile planniq-way--pm-agile], W.css_classes("PM²-Agile")
    assert_equal %w[planniq-way planniq-way--classic planniq-way--pmbok-predictive], W.css_classes("PMBOK (predictive)")
  end

  def test_every_choice_has_the_icon_of_the_twin
    W::CHOICES.each { |choice| assert_match(/\AM[0-9 .a-zA-Z-]+\z/, choice.icon, choice.key) }
  end

  def test_agile_ways_are_told_from_classic_ones
    assert W.agile?("Scrum")
    assert W.agile?("PM²-Agile")
    assert W.agile?("SAFe")
    refute W.agile?("Waterfall")
    refute W.agile?("Agifall")
    refute W.agile?(nil)
  end

  def test_the_level_label_is_nil_without_rails
    assert_nil OpenProject::Planniq.level_label(Object.new)
  end
end
