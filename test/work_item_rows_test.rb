# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/project_rows"
require "open_project/planniq/work_item_rows"

# The rows of the global Work items list (change work-items): groups per project, nesting and the views.
class WorkItemRowsTest < Minitest::Test
  W = OpenProject::Planniq::WorkItemRows
  P = W::Project
  TODAY = Date.new(2026, 10, 14) # a Wednesday

  def projects
    [P.new(id: 1, name: "Digital Schleswig-Holstein", label: "Portfolio"),
     P.new(id: 41, name: "Northwind rollout Lyon", label: "Project", way: "PM²-Agile", portfolio: "Customer rollouts"),
     P.new(id: 44, name: "OpenProject core", label: "Project")]
  end

  def entries
    [{ id: 10, subject: "Digital sovereignty", project_id: 1, type: "Goal", status: "In development", assignee_id: 7 },
     { id: 11, subject: "2,000 civil servants", project_id: 1, parent_id: 10, type: "Key result", status: "In development" },
     { id: 58_412, subject: "Link Nextcloud project folders", project_id: 41, type: "Feature", status: "New",
       due: Date.new(2026, 10, 30), assignee_id: 7 },
     { id: 58_455, subject: "Prepare demo", project_id: 41, type: "Task", status: "New", due: Date.new(2026, 10, 13) },
     { id: 58_440, subject: "Send OIDC settings", project_id: 41, type: "Task", status: "In development", due: Date.new(2026, 10, 16) },
     { id: 99, subject: "Child of a work item elsewhere", project_id: 41, parent_id: 12_345, type: "Task", status: "New" }]
  end

  def test_grouped_by_project_in_the_order_of_projects_with_children_one_step_in
    built = W.build(entries, projects)

    assert_equal ["Digital Schleswig-Holstein", "Northwind rollout Lyon"], built[:groups].keys
    assert_equal [[10, 0], [11, 1], [99, 0], [58_412, 0], [58_440, 0], [58_455, 0]], built[:rows].map { |r| [r[:id], r[:level]] }
    assert_equal "Project · PM²-Agile", built[:groups]["Northwind rollout Lyon"][:kind]
    assert_equal "portfolio Customer rollouts", built[:groups]["Northwind rollout Lyon"][:owner]
    assert_equal "Portfolio", built[:groups]["Digital Schleswig-Holstein"][:kind]
  end

  # Grouped by (12 November 2026): by type the work items are flat and name their project; not grouped has no groups.
  def test_grouped_by_type_status_portfolio_or_not_at_all
    built = W.build(entries, projects)
    by_type = W.regroup(built, "type", projects)
    assert_equal %w[Goal Key\ result Task Feature].map { |t| t.tr("\\", "") }, by_type[:groups].keys
    assert_equal "Type", by_type[:groups]["Task"][:kind]
    assert(by_type[:rows].all? { |r| r[:level].zero? })
    assert_equal "Digital Schleswig-Holstein", by_type[:rows].find { |r| r[:id] == 11 }[:from]
    assert_equal ["Uncategorized", "Customer rollouts"], W.regroup(built, "portfolio", projects)[:groups].keys
    assert_equal ["In development", "New"], W.regroup(built, "status", projects)[:groups].keys
    none = W.regroup(built, "none", projects)
    assert_empty none[:groups]
    assert(none[:rows].all? { |r| r[:group].nil? })
    assert_same built, W.regroup(built, "project", projects)
  end

  def test_work_in_no_portfolio_gathers_last_under_uncategorized
    entries = [{ id: 5, subject: "Ticket", project_id: 44, type: "Task" },
               { id: 6, subject: "Sub-ticket", project_id: 44, parent_id: 5, type: "Task" },
               { id: 7, subject: "Rollout", project_id: 41, type: "Task" }]
    built = W.build(entries, projects)

    assert_equal ["Northwind rollout Lyon", "Uncategorized"], built[:groups].keys
    assert_equal "not in a portfolio", built[:groups]["Uncategorized"][:owner]
    assert_equal [[7, "Northwind rollout Lyon", nil], [5, "Uncategorized", "OpenProject core"], [6, "Uncategorized", "OpenProject core"]],
                 built[:rows].map { |r| [r[:id], r[:group], r[:from]] }
  end

  def test_all_open_and_closed_give_the_state
    assert_equal "all", W.state_of(open: true, closed: true)
    assert_equal "closed", W.state_of(open: false, closed: true)
    assert_equal "open", W.state_of(open: true, closed: false)
    assert_equal "closed", W.state_of(open: false, closed: false, current: "closed")
  end

  def test_the_views
    assert_equal [10, 58_412], W.view(entries, "mine", user_id: 7, today: TODAY).map(&:id)
    assert_equal [58_440], W.view(entries, "due_this_week", user_id: 7, today: TODAY).map(&:id)
    assert_equal [58_455], W.view(entries, "overdue", user_id: 7, today: TODAY).map(&:id)
    assert_equal 6, W.view(entries, "open", user_id: 7, today: TODAY).length
  end

  def test_due_dates_and_facets
    row = W.build(entries, projects)[:rows].find { |r| r[:id] == 58_412 }

    assert_equal "30 Oct", W.due_text(Date.new(2026, 10, 30), today: TODAY)
    assert_equal "15 Jan 2027", W.due_text(Date.new(2027, 1, 15), today: TODAY)
    assert_equal "no date", W.due_text(nil)
    assert_equal({ "Type" => "Feature", "Status" => "New", "Priority" => "Not set", "Start date" => "No start date" }, row[:facets])
    assert_equal "Started", W.start_group(Date.new(2026, 10, 1), today: TODAY)
    assert_equal "This week", W.start_group(Date.new(2026, 10, 16), today: TODAY)
    assert_equal "Later", W.start_group(Date.new(2026, 11, 2), today: TODAY)
  end
  def test_the_release_view_is_the_epic_and_everything_under_it
    entries = [{ id: 1, subject: "Release 16.5 scope", type: "Epic", parent_id: nil },
               { id: 2, subject: "Login", type: "Feature", parent_id: 1 },
               { id: 3, subject: "Button", type: "Task", parent_id: 2 },
               { id: 4, subject: "Other", type: "Task", parent_id: nil }]
    rows = OpenProject::Planniq::WorkItemRows.view(entries, "release", user_id: 1)
    assert_equal [1, 2, 3], rows.map(&:id)
  end

  def test_the_current_sprint_and_the_current_pi
    entries = [{ id: 1, project_id: 1, current_sprint: true, current_pi: true }, { id: 2, project_id: 1, current_pi: true },
               { id: 3, project_id: 2 }]
    assert_equal [1], W.view(entries, "sprint", user_id: 7).map(&:id)
    assert_equal [1, 2], W.view(entries, "pi", user_id: 7).map(&:id)
  end

  def test_a_chain_reads_top_down_across_projects
    projects = [P.new(id: 1, name: "Portfolio", label: "Portfolio"), P.new(id: 2, name: "Train", portfolio: "Portfolio"),
                P.new(id: 3, name: "Team", portfolio: "Portfolio")]
    entries = [{ id: 10, project_id: 1, type: "Goal" }, { id: 20, project_id: 2, parent_id: 10, type: "Epic" },
               { id: 30, project_id: 3, parent_id: 20, type: "Feature" }, { id: 40, project_id: 3, type: "Task" }]
    rows = W.build(entries, projects)[:rows]
    assert_equal [[10, 0, "Portfolio", nil], [20, 1, "Portfolio", "Train"], [30, 2, "Portfolio", "Team"], [40, 0, "Team", nil]],
                 rows.map { |r| r.values_at(:id, :level, :group, :from) }
  end
end
