# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/project_rows"

# The rows of the Projects list (change projects-list): groups, levels and the rule of every column.
class ProjectRowsTest < Minitest::Test
  R = OpenProject::Planniq::ProjectRows

  def entry(id, name, parent = nil, kind = :project, **rest)
    { id:, identifier: name.downcase.tr(" ", "-"), name:, parent_id: parent, kind:, members: 3 }.merge(rest)
  end

  def tree
    R.build([
              entry(1, "Digital Schleswig-Holstein", nil, :portfolio, owner: "Anke Petersen"),
              entry(30, "Workplace solution train", 1, :solution_train, way: :safe),
              entry(31, "Workplace ART", 30, :release_train, way: :art),
              entry(62, "Team Core", 31, :scrum_team, way: :scrum),
              entry(61, "Team Lyon", 31, :scrum_team, way: :scrum),
              entry(21, "Data centre move Kiel", 1, :program),
              entry(2, "Customer rollouts", nil, :portfolio),
              entry(41, "Northwind rollout Lyon", 2, :project, way: :pm2agile),
              entry(90, "Loose project")
            ])
  end

  def test_portfolios_are_groups_and_levels_go_one_step_in
    result = tree

    assert_equal ["Customer rollouts", "Digital Schleswig-Holstein", "Uncategorized"], result[:groups].keys
    assert_equal "Anke Petersen", result[:groups]["Digital Schleswig-Holstein"][:owner]
    names = result[:rows].map { |row| [row[:name], row[:level], row[:group]] }
    assert_equal [["Northwind rollout Lyon", 0, "Customer rollouts"],
                  ["Data centre move Kiel", 0, "Digital Schleswig-Holstein"],
                  ["Workplace solution train", 0, "Digital Schleswig-Holstein"],
                  ["Workplace ART", 1, "Digital Schleswig-Holstein"],
                  ["Team Core", 2, "Digital Schleswig-Holstein"],
                  ["Team Lyon", 2, "Digital Schleswig-Holstein"],
                  ["Loose project", 0, "Uncategorized"]], names
  end

  def test_labels_and_ways
    rows = tree[:rows].to_h { |row| [row[:name], row] }

    assert_equal "Program", rows["Data centre move Kiel"][:label]
    assert_equal "Scrum team", rows["Team Lyon"][:label]
    assert_equal "Scrum", rows["Team Lyon"][:way]
    assert_equal "Agile", rows["Team Lyon"][:way_family]
    assert_equal "Project", rows["Loose project"][:label]
  end

  def test_trains_and_teams_are_long_lived
    rows = tree[:rows].to_h { |row| [row[:name], row] }

    assert_equal "Long-lived", rows["Workplace ART"][:finish_text]
    assert_equal "Long-lived", rows["Team Core"][:facets]["Finishes"]
  end

  def test_status_with_requested_and_archived
    built = R.build([entry(1, "A", nil, :project, status: :at_risk), entry(2, "B", nil, :project, status: :on_track, requested: true),
                     entry(3, "C", nil, :project, status: :finished, archived: true), entry(4, "D")])[:rows]

    assert_equal ["At risk", "Requested", "Archived", "–"], built.map { |row| row[:status] }
  end

  def test_progress_from_work_then_closed_share
    built = R.build([entry(1, "A", nil, :project, work: 40, done: 25), entry(2, "B", nil, :project, closed_share: 0.333),
                     entry(3, "C", nil, :project, requested: true, work: 10, done: 5), entry(4, "D")])[:rows]

    assert_equal [63, 33, nil, nil], built.map { |row| row[:progress] }
    assert_equal ["63%", "33%", "not started yet", "–"], built.map { |row| row[:progress_text] }
  end

  def test_finish_dates_and_requests
    built = R.build([entry(1, "A", nil, :project, finish: Date.new(2026, 11, 2)),
                     entry(2, "B", nil, :project, finish: Date.new(2027, 2, 1), requested: true)])[:rows]

    assert_equal ["2 Nov 2026", "wanted 1 Feb 2027"], built.map { |row| row[:finish_text] }
    assert_equal ["2026-11-02", "2027-02-01"], built.map { |row| row[:finish_sort] }
    assert_equal %w[2026 2027], built.map { |row| row[:facets]["Finishes"] }
  end

  def test_the_note_has_members_and_the_first_line_of_the_explanation
    single = R.build([entry(1, "A", nil, :project, members: 1, explanation: "<p>Phase 1 report due</p>\nmore")])[:rows].first

    assert_equal "1 member · Phase 1 report due", single[:note]
    assert_equal "3 members", R.note(R::Entry.new(members: 3))
  end

  def test_facets_name_the_twins_filters
    row = tree[:rows].find { |r| r[:name] == "Team Lyon" }

    assert_equal({ "Way of working" => "Scrum", "Label" => "Scrum team", "Lead" => "No lead", "Status" => "Not set",
                   "Portfolio" => "Digital Schleswig-Holstein", "Finishes" => "Long-lived" }, row[:facets])
  end
end
