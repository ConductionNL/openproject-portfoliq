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
  # Grouped by phase (12 November 2026): the phase each classic or hybrid project is in today; agile teams in the
  # phase of the project they belong to, else apart.
  def test_rows_group_by_the_phase_projects_are_in_and_agile_teams_have_none
    d = ->(s) { Date.parse(s) }
    life = ->(*names) { names.each_with_index.map { |(n, f, t), i| { name: n, from: f && d.(f), to: t && d.(t), position: i + 1 } } }
    result = R.build([
                       entry(1, "Sovereignty", nil, :portfolio),
                       entry(10, "Inventory", 1, :project, way: :waterfall,
                                                          phases: life.(["Initiating", "2026-01-01", "2026-03-31"], ["Executing", "2026-04-01", "2026-12-31"])),
                       entry(11, "Compliance", 1, :project, way: :pm2,
                                                            phases: life.(["Initiating", "2026-10-01", "2026-12-31"], ["Executing", "2027-01-01", "2027-06-30"])),
                       entry(20, "Migration", 1, :program, way: :hybrid, phases: life.(["Initiating", "2025-01-01", "2025-06-30"], ["Executing", "2025-07-01", "2027-12-31"])),
                       entry(21, "Team Mail", 20, :scrum_team, way: :scrum, phases: life.(["Initiating", "2026-10-01", "2026-12-31"])),
                       entry(30, "OSPO", 1, :scrum_team, way: :kanban),
                       entry(31, "Workplace ART", 1, :release_train),
                       entry(40, "Records", 1, :project, way: :waterfall)
                     ], by: :phase, today: d.("2026-11-12"))

    assert_equal ["Initiating", "Executing", "No phases set", "Agile, no phases"], result[:groups].keys
    assert_equal "Phase", result[:groups]["Executing"][:kind]
    assert_equal [["Compliance", 0, "Initiating"], ["Inventory", 0, "Executing"], ["Migration", 0, "Executing"], ["Team Mail", 1, "Executing"],
                  ["Records", 0, "No phases set"], ["OSPO", 0, "Agile, no phases"], ["Workplace ART", 0, "Agile, no phases"]],
                 result[:rows].map { |row| [row[:name], row[:level], row[:group]] }
  end
  # Grouped by portfolio phase (12 November 2026): the phases of the portfolio run across its projects; a project sits
  # in the one it starts in, or the one its attribute names; a team where its programme is.
  def test_rows_without_groups_are_one_list
    result = R.build([entry(1, "Sovereignty", nil, :portfolio), entry(10, "Compliance", 1, :project), entry(20, "Programme", 1, :program), entry(21, "Team", 20, :scrum_team)], by: :none)

    assert_empty result[:groups]
    assert_equal [["Compliance", 0, nil], ["Programme", 0, nil], ["Team", 1, nil]], result[:rows].map { |row| [row[:name], row[:level], row[:group]] }
  end

  def test_rows_group_by_the_portfolio_phase_projects_start_in
    d = ->(s) { Date.parse(s) }
    life = [{ name: "Analysis", from: d.("2026-01-01"), to: d.("2026-03-31"), position: 1 },
            { name: "Migration", from: d.("2026-04-01"), to: d.("2027-12-31"), position: 2 }]
    result = R.build([
                       entry(1, "Sovereignty", nil, :portfolio, phases: life),
                       entry(10, "Compliance", 1, :project, way: :waterfall, start: d.("2026-01-15")),
                       entry(20, "Migration programme", 1, :program, way: :hybrid, start: d.("2026-05-01")),
                       entry(21, "Team Mail", 20, :scrum_team, way: :scrum, start: d.("2026-01-02")),
                       entry(30, "Licence exit", 1, :project, way: :pm2, start: d.("2026-02-01"), portfolio_phase: "Migration"),
                       entry(40, "Records", 1, :project, way: :waterfall),
                       entry(2, "Rollouts", nil, :portfolio),
                       entry(50, "Lyon", 2, :project, way: :pm2)
                     ], by: :portfolio_phase)

    assert_equal ["Rollouts", "Sovereignty · Analysis", "Sovereignty · Migration", "Sovereignty · Portfolio phase not set"], result[:groups].keys
    assert_equal ["Phase", "Analysis", "Sovereignty"], result[:groups]["Sovereignty · Analysis"].values_at(:kind, :label, :note)
    assert_equal "no portfolio phases", result[:groups]["Rollouts"][:note]
    assert_equal [["Lyon", 0, "Rollouts"], ["Compliance", 0, "Sovereignty · Analysis"], ["Licence exit", 0, "Sovereignty · Migration"],
                  ["Migration programme", 0, "Sovereignty · Migration"], ["Team Mail", 1, "Sovereignty · Migration"],
                  ["Records", 0, "Sovereignty · Portfolio phase not set"]],
                 result[:rows].map { |row| [row[:name], row[:level], row[:group]] }
  end
end
