# frozen_string_literal: true

module OpenProject
  module Planniq
    # Delivery (change delivery, ADRs 0013, 0032; OpDelivery, OpCode, OpPipelines, OpPackages, OpTests): the branch a
    # work item gets on Start work, which branches, pull requests and runs belong to a work item, the version in each
    # environment, and what a test run says. Plain Ruby over hashes from Forgejo's API; DeliveryPages loads.
    module Delivery
      ENVIRONMENTS = %w[development test production].freeze
      RESULTS = %w[passed failed blocked].freeze
      TABS = %w[code pipelines packages tests releases].freeze
      # Global Delivery (OpDelivery).
      GLOBAL_TABS = %w[overview releases code pipelines packages tests].freeze

      class << self
        # "op-123-cannot-open-the-folder": the work item's number and the first words of its subject.
        def branch_name(id, subject)
          words = subject.to_s.unicode_normalize(:nfkd).encode("ASCII", invalid: :replace, undef: :replace, replace: "")
                         .downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
          slug = words.split("-").reduce("") { |s, w| s.empty? ? w : (s.length + w.length + 1 > 40 ? s : "#{s}-#{w}") }
          ["op", id, (slug unless slug.empty?)].compact.join("-")
        end

        # The work item a branch, pull request or commit names: a branch op-123-..., or #123 or OP-123 in a text.
        def work_item_id(text)
          text = text.to_s
          (text[/\Aop-(\d+)(?:-|\z)/i, 1] || text[/(?:\A|[\s(\[])(?:#|OP-)(\d+)\b/i, 1])&.to_i
        end

        # What belongs to a work item: { branches:, pulls:, runs: } of the lists Forgejo gives.
        def for_work_item(id, branches:, pulls:, runs:)
          mine = ->(*texts) { texts.any? { |t| work_item_id(t) == id } }
          own = branches.select { |b| mine.call(b["name"]) }
          names = own.map { |b| b["name"] }
          { branches: own,
            pulls: pulls.select { |p| names.include?(p.dig("head", "ref")) || mine.call(p["title"], p.dig("head", "ref")) },
            runs: runs.select { |r| names.include?(r["head_branch"]) || mine.call(r["display_title"] || r["name"]) } }
        end

        # A pull request's state: :open, :merged or :closed.
        def pull_state(pull)
          return :merged if pull["merged"]

          pull["state"] == "open" ? :open : :closed
        end

        # The version in each environment: the latest deploy that reached it ({ environment:, version:, state:, at: }).
        def environments(deploys)
          ENVIRONMENTS.to_h do |env|
            latest = deploys.select { |d| d[:environment] == env && d[:state] == "done" }.max_by { |d| d[:at] }
            [env, latest]
          end
        end

        # What a pipeline step that waits for approval hears: approved, rejected or waiting.
        def deploy_answer(chain_state)
          case chain_state
          when :approved then "approved"
          when :rejected, :changes then "rejected"
          else "waiting"
          end
        end

        # A test run's results: counts per result, not run, and the pass rate of the cases that ran.
        # How often a project goes to production, from the days of its deploys, newest or oldest first.
        def cadence(days)
          return nil if days.length < 2

          sorted = days.sort
          gap = (sorted.last - sorted.first).to_f / (sorted.length - 1)
          if gap <= 4 then :twice_a_week
          elsif gap <= 9 then :weekly
          elsif gap <= 18 then :every_two_weeks
          else :monthly
          end
        end

        # What the last test run of a pipeline says: { state: :failing, count: } or { state: :healthy }, none without a run.
        def pipeline(summary)
          return { state: :none } unless summary

          summary["failed"].to_i.positive? ? { state: :failing, count: summary["failed"] } : { state: :healthy }
        end

        # What Forgejo's runs say, newest per workflow: a run in progress, failures, or healthy; nil without runs.
        def pipeline_from_runs(runs)
          return nil if runs.empty?

          latest = runs.group_by { |r| r["name"] || r["workflow_id"] }.values.map { |list| list.max_by { |r| r["created_at"].to_s } }
          failed = latest.count { |r| r["status"] == "failure" }
          return { state: :failing, count: failed } if failed.positive?
          return { state: :running } if latest.any? { |r| %w[running waiting].include?(r["status"]) }

          { state: :healthy }
        end

        # A plan or suite from the last result of each of its cases, nil for a case that never ran.
        def plan_row(states)
          counts = RESULTS.to_h { |r| [r, states.count(r)] }
          not_run = states.count(&:nil?)
          state = if counts["failed"].positive? then :failing
                  elsif not_run.positive? || counts["blocked"].positive? then :in_progress
                  else :passed
                  end
          counts.merge("cases" => states.length, "not_run" => not_run, "state" => state,
                       "rate" => states.empty? ? 0 : (100.0 * counts["passed"] / states.length).round)
        end

        def summary(results, cases)
          counts = RESULTS.to_h { |r| [r, results.count { |x| x[:state] == r }] }
          ran = counts.values.sum
          counts.merge("not_run" => [cases - ran, 0].max, "rate" => ran.zero? ? nil : (100.0 * counts["passed"] / ran).round)
        end
      end
    end
  end
end
