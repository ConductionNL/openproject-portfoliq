# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/flow"

# The engine of Workflows (change workflows): triggers, conditions, approvals with branches, actions and the log.
class FlowTest < Minitest::Test
  F = OpenProject::Planniq::Flow

  # Records what the engine asks; approvals answer from a queue.
  class Adapter
    attr_reader :acted

    def initialize(checks: [], approvals: [])
      @checks = checks
      @approvals = approvals
      @acted = []
    end

    def check(_step) = @checks.shift != false
    def approve(_step) = @approvals.shift || :pending

    def act(step)
      @acted << step["action"]
      ["done", nil]
    end
  end

  def steps
    [{ "kind" => "condition", "field" => "type", "value" => "Request" },
     { "kind" => "approval", "approvers" => ["Anke"],
       "approved" => [{ "kind" => "action", "action" => "nextcloud_folder", "value" => "{subject}" }],
       "rejected" => [{ "kind" => "action", "action" => "notify", "value" => "author" }] },
     { "kind" => "action", "action" => "set_status", "value" => "Closed" }]
  end

  def test_triggers
    assert F.fires?({ "event" => "status_reached", "type" => "Request", "status" => "Approved" },
                    { kind: :changed, type: "Request", status: "Approved", status_changed: true })
    refute F.fires?({ "event" => "status_reached", "status" => "Approved" }, { kind: :changed, status: "Approved", status_changed: false })
    refute F.fires?({ "event" => "created", "type" => "Risk" }, { kind: :created, type: "Request" })
    assert F.fires?({ "event" => "created", "type" => "" }, { kind: :created, type: "Request" })
    refute F.fires?({ "event" => "sometimes" }, { kind: :created })
  end

  def test_a_run_waits_at_an_approval_and_goes_on_down_its_branch
    adapter = Adapter.new
    first = F.run(steps, adapter)
    assert_equal :waiting, first[:state]
    assert_equal [1], first[:path]
    assert_equal %w[passed waiting], first[:log].map { |l| l[:outcome] }

    later = F.run(steps, Adapter.new(approvals: [:approved]).tap { |a| @a = a }, path: [1])
    assert_equal :done, later[:state]
    assert_equal %w[nextcloud_folder], @a.acted, "the approved branch, then the end of that branch"
  end

  def test_rejected_takes_the_other_branch_and_a_failing_condition_stops
    adapter = Adapter.new(approvals: [:rejected])
    F.run(steps, adapter)
    assert_equal %w[notify], adapter.acted

    stopped = F.run(steps, Adapter.new(checks: [false]))
    assert_equal :stopped, stopped[:state]
  end

  def test_every_branch_ends
    assert F.valid?(steps)
    refute F.valid?([{ "kind" => "approval", "approved" => [] }])
    assert_includes F.errors([{ "kind" => "action", "action" => "fly" }]), "main 1: unknown action"
  end

  def test_steps_go_in_and_out_at_a_path
    added = F.insert(steps, [1, "approved", 1], { "kind" => "approval", "approvers" => ["admin"] })
    assert_equal [], F.at(added, [1, "approved", 1])["rejected"]
    assert_equal 1, steps[1]["approved"].length, "the steps given are not changed"
    assert F.valid?(added)
    assert_equal "set_status", F.remove(steps, [1])[1]["action"]
    assert_equal "condition", F.insert([], [0], { "kind" => "condition" })[0]["kind"]
  end
end
