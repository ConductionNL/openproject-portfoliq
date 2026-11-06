# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/delivery"

# Delivery (change delivery): branch names, what belongs to a work item, environments, deploy answers and test runs.
class DeliveryTest < Minitest::Test
  D = OpenProject::Planniq::Delivery

  def test_start_work_names_the_branch_after_the_work_item
    assert_equal "op-123-cannot-open-project-folder-after-rename", D.branch_name(123, "Cannot open project folder after rename!")
    assert_equal "op-7-gantt-pdf-misses-the-last-weeks", D.branch_name(7, "Gantt PDF misses the last weeks")
    assert_equal "op-8-carre-ecole", D.branch_name(8, "Carré école")
    assert_equal "op-9", D.branch_name(9, "!!!")
    assert_operator D.branch_name(1, "word " * 30).length, :<=, 45
  end

  def test_a_branch_or_text_names_its_work_item
    assert_equal 123, D.work_item_id("op-123-cannot-open")
    assert_equal 45, D.work_item_id("Fix the export (#45)")
    assert_equal 45, D.work_item_id("OP-45 map export")
    assert_nil D.work_item_id("main")
    assert_nil D.work_item_id("version 1.2#3")
  end

  def test_what_belongs_to_a_work_item
    out = D.for_work_item(12, branches: [{ "name" => "op-12-map" }, { "name" => "main" }],
                              pulls: [{ "title" => "Map export", "head" => { "ref" => "op-12-map" } }, { "title" => "Other #13", "head" => { "ref" => "x" } }],
                              runs: [{ "head_branch" => "op-12-map" }, { "head_branch" => "main", "display_title" => "Release" }])
    assert_equal ["op-12-map"], out[:branches].map { |b| b["name"] }
    assert_equal 1, out[:pulls].length
    assert_equal 1, out[:runs].length
    assert_equal :merged, D.pull_state({ "merged" => true, "state" => "closed" })
    assert_equal :open, D.pull_state({ "state" => "open" })
  end

  def test_environments_and_deploy_answers
    deploys = [{ environment: "test", version: "1.2", state: "done", at: 2 }, { environment: "test", version: "1.3", state: "done", at: 3 },
               { environment: "production", version: "1.3", state: "waiting", at: 4 }]
    env = D.environments(deploys)
    assert_equal "1.3", env["test"][:version]
    assert_nil env["production"], "a deploy still waiting is not there yet"
    assert_equal "approved", D.deploy_answer(:approved)
    assert_equal "rejected", D.deploy_answer(:changes)
    assert_equal "waiting", D.deploy_answer(:pending)
  end

  def test_a_test_run_summary
    s = D.summary([{ state: "passed" }, { state: "passed" }, { state: "failed" }, { state: "blocked" }], 6)
    assert_equal 2, s["passed"]
    assert_equal 2, s["not_run"]
    assert_equal 50, s["rate"]
    assert_nil D.summary([], 3)["rate"]
  end
  def test_how_often_a_project_goes_to_production
    d = Date.new(2026, 11, 1)
    assert_nil OpenProject::Planniq::Delivery.cadence([d])
    assert_equal :twice_a_week, OpenProject::Planniq::Delivery.cadence([d, d + 3, d + 6])
    assert_equal :weekly, OpenProject::Planniq::Delivery.cadence([d, d + 7])
    assert_equal :every_two_weeks, OpenProject::Planniq::Delivery.cadence([d, d + 14])
    assert_equal :monthly, OpenProject::Planniq::Delivery.cadence([d, d + 30])
  end

  def test_a_pipeline_reads_the_last_test_run
    assert_equal({ state: :none }, OpenProject::Planniq::Delivery.pipeline(nil))
    assert_equal({ state: :healthy }, OpenProject::Planniq::Delivery.pipeline({ "failed" => 0 }))
    assert_equal({ state: :failing, count: 2 }, OpenProject::Planniq::Delivery.pipeline({ "failed" => 2 }))
  end
  def test_a_pipeline_reads_forgejo_runs_newest_first
    delivery = OpenProject::Planniq::Delivery
    assert_nil delivery.pipeline_from_runs([])
    old = { "name" => "checks", "status" => "failure", "created_at" => "2026-11-01" }
    new = { "name" => "checks", "status" => "success", "created_at" => "2026-11-02" }
    assert_equal({ state: :healthy }, delivery.pipeline_from_runs([old, new]))
    assert_equal({ state: :failing, count: 1 }, delivery.pipeline_from_runs([old]))
    assert_equal({ state: :running }, delivery.pipeline_from_runs([new.merge("status" => "running")]))
  end

  def test_a_plan_row_says_how_a_plan_stands
    delivery = OpenProject::Planniq::Delivery
    row = delivery.plan_row(["passed", "passed", "failed", nil])
    assert_equal 4, row["cases"]
    assert_equal 1, row["not_run"]
    assert_equal :failing, row["state"]
    assert_equal 50, row["rate"]
    assert_equal :in_progress, delivery.plan_row(["passed", nil])["state"]
    assert_equal :in_progress, delivery.plan_row(%w[passed blocked])["state"]
    assert_equal :passed, delivery.plan_row(%w[passed])["state"]
    assert_equal 0, delivery.plan_row([])["rate"]
  end
end
