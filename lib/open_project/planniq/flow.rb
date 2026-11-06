# frozen_string_literal: true

module OpenProject
  module Planniq
    # The engine of Workflows (change workflows, ADR 0033; OpWorkflows): a workflow is a trigger and a list of steps;
    # an approval step has an approved and a rejected branch, each a list of steps. A run walks the steps, stops at a
    # condition that does not hold, waits at an approval until it is decided, and logs every step. Plain Ruby over
    # hashes and an adapter that does the work in OpenProject; WorkflowsPage connects it.
    module Flow
      EVENTS = %w[created changed status_reached project_created date_reached budget_limit period_ends].freeze
      # The events that do not come from a change: the daily round checks them.
      SCHEDULED = %w[date_reached budget_limit period_ends].freeze
      KINDS = %w[condition approval action].freeze
      ACTIONS = %w[set_field set_status create_work_item notify post_news post_element nextcloud_folder wait].freeze

      class << self
        # Whether a trigger fires: trigger { "event", "type", "status" }; event { kind: :created | :changed, type:,
        # status:, status_changed: }.
        def fires?(trigger, event)
          return false unless trigger.is_a?(Hash) && EVENTS.include?(trigger["event"])
          return false if filled?(trigger["type"]) && trigger["type"] != event[:type]

          case trigger["event"]
          when "created" then event[:kind] == :created
          when "changed" then event[:kind] == :changed
          when "status_reached" then event[:status_changed] && event[:status] == trigger["status"]
          when "project_created" then event[:kind] == :project_created
          else SCHEDULED.include?(trigger["event"]) && event[:kind] == trigger["event"].to_sym
          end
        end

        # Whether a value is one of a condition's values, separated by commas.
        def one_of?(actual, values) = values.to_s.split(",").map(&:strip).include?(actual.to_s)

        # Walks the steps from a path ([index] in the main list, or [index, "approved"|"rejected", index, ...]) and
        # returns { state: :done | :stopped | :waiting, path:, log: [{ step:, outcome:, note: }] }. The adapter answers
        # check(step) for a condition, approve(step) for an approval (starts it, returns :pending or its outcome) and
        # act(step) for an action ([outcome, note]).
        def run(steps, adapter, path: [0])
          log = []
          list, index, prefix = locate(steps, path)
          while index < list.length
            step = list[index]
            here = prefix + [index]
            case step["kind"]
            when "condition"
              unless adapter.check(step)
                log << { step: here, outcome: "stopped", note: describe(step) }
                return { state: :stopped, path: here, log: }
              end
              log << { step: here, outcome: "passed", note: describe(step) }
            when "approval"
              outcome = adapter.approve(step)
              if outcome == :pending
                log << { step: here, outcome: "waiting", note: describe(step) }
                return { state: :waiting, path: here, log: }
              end
              log << { step: here, outcome: outcome.to_s, note: describe(step) }
              branch = outcome.to_s == "approved" ? "approved" : "rejected"
              rest = run(steps, adapter, path: here + [branch, 0])
              return rest.merge(log: log + rest[:log])
            when "action"
              outcome, note = adapter.act(step)
              log << { step: here, outcome: outcome.to_s, note: note || describe(step) }
              return { state: :waiting, path: here, log: } if outcome.to_s == "waiting"
            end
            index += 1
          end
          { state: :done, path: prefix + [index], log: }
        end

        # Every branch ends: the steps are known kinds, an approval has both branches as lists, an action is known.
        def valid?(steps) = errors(steps).empty?

        def errors(steps, where = "main")
          return ["#{where}: not a list"] unless steps.is_a?(Array)

          steps.each_with_index.flat_map do |step, i|
            at = "#{where} #{i + 1}"
            if !KINDS.include?(step["kind"]) then ["#{at}: unknown kind"]
            elsif step["kind"] == "action" && !ACTIONS.include?(step["action"]) then ["#{at}: unknown action"]
            elsif step["kind"] == "approval" then errors(step["approved"], "#{at} approved") + errors(step["rejected"], "#{at} rejected")
            else []
            end
          end
        end

        # The steps with a step put in at a path (before what is there now); an approval gets empty branches.
        def insert(steps, path, step)
          step = step.merge("approved" => [], "rejected" => []) if step["kind"] == "approval"
          edit(steps, path) { |list, i| list.insert(i.clamp(0, list.length), step) }
        end

        # The steps without the step at a path, and its branches.
        def remove(steps, path) = edit(steps, path) { |list, i| list.delete_at(i) }

        # The steps with new values on the step at a path; a blank value clears the field.
        def update(steps, path, values)
          edit(steps, path) do |list, i|
            step = list[i] or next
            values.each { |key, value| filled?(value) ? step[key] = value : step.delete(key) }
          end
        end

        # The step at a path, or nil.
        def at(steps, path)
          list, index, = locate(steps, path)
          list[index]
        rescue StandardError
          nil
        end

        # The list of steps a path points into: [list, index, prefix].
        def locate(steps, path)
          list = steps
          prefix = []
          rest = path.dup
          while rest.length > 1
            i = rest.shift
            branch = rest.shift
            prefix += [i, branch]
            list = (list[i] || {})[branch] || []
          end
          [list, rest.first.to_i, prefix]
        end

        def edit(steps, path)
          copy = Marshal.load(Marshal.dump(steps))
          list, index, = locate(copy, path)
          yield list, index
          copy
        end

        def filled?(value) = !(value.nil? || value.to_s.strip.empty?)

        def describe(step)
          return step["title"] if filled?(step["title"])

          case step["kind"]
          when "condition" then "#{step['field']} is #{step['value']}"
          when "approval" then "approval by #{Array(step['approvers']).join(', ')}"
          else [step["action"], step["value"]].compact.join(": ")
          end
        end
      end
    end
  end
end
