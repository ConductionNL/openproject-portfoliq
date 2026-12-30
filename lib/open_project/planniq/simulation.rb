# frozen_string_literal: true

require "yaml"

module OpenProject
  module Planniq
    # The rules of a simulation: scenarios, what falls due on a day, whether a check passes, and the score (ADR 0041).
    # A scenario is a file in config/simulations, with no code in it: its checks compare a fact of the project with a
    # value. Plain Ruby; SimulationRuns does the work in OpenProject. Only a server with SIMULATION_SERVER=1 has any of it.
    module Simulation
      DIR = File.expand_path("../../../config/simulations", __dir__)
      FACTS = %w[risks risks_unowned issues changes decisions phases_dated overdue_open sprint_items sprint_items_later
                 points_in_sprints stories_ready links].freeze
      OPERATORS = { ">=" => :>=, "<=" => :<=, "==" => :== }.freeze
      KINDS = { "risk" => "Risk", "issue" => "Issue", "change" => "Change request" }.freeze
      STEPS = [1, 7].freeze
      STALE_DAYS = 30

      class << self
        def server? = ENV["SIMULATION_SERVER"] == "1"

        def scenarios
          Dir[File.join(DIR, "*.yml")].sort.map { |path| YAML.safe_load_file(path) }
        end

        def scenario(key) = scenarios.find { |s| s["key"] == key.to_s }

        # What a scenario gets wrong; empty when it can be played.
        def problems(scenario)
          list = %w[key method way title length].select { |name| scenario[name].to_s.empty? }.map { |name| "no #{name}" }
          Array(scenario["checks"]).each do |check|
            list << "#{check['key']}: unknown fact #{check['fact']}" unless FACTS.include?(check["fact"])
            list << "#{check['key']}: unknown operator #{check['op']}" unless OPERATORS.key?(check["op"])
            list << "#{check['key']}: day past the end" if check["day"].to_i > scenario["length"].to_i
          end
          Array(scenario["events"]).each do |event|
            list << "#{event['key']}: unknown kind #{event['kind']}" unless KINDS.key?(event["kind"])
            list << "#{event['key']}: no choices" if Array(event["choices"]).empty?
          end
          list
        end

        # What falls due after one day, up to and including another.
        def due(items, after, upto) = Array(items).select { |item| item["day"].to_i > after && item["day"].to_i <= upto }

        def passed?(check, facts)
          value = facts[check["fact"]]
          !value.nil? && value.public_send(OPERATORS.fetch(check["op"]), check["value"])
        end

        def choice(event, key) = Array(event["choices"]).find { |c| c["key"] == key.to_s }

        # The events that have fired and wait for an answer.
        def waiting(scenario, day, choices)
          due(scenario["events"], -1, day).reject { |event| choices.key?(event["key"]) }
        end

        # What is next: the moments still to come, earliest first.
        def upcoming(scenario, day) = due(scenario["checks"], day, scenario["length"].to_i).sort_by { |c| c["day"].to_i }

        def score(scenario, results, choices)
          checks = Array(scenario["checks"])
          events = Array(scenario["events"])
          got = checks.sum { |c| results.dig(c["key"], "passed") ? c["points"].to_i : 0 } +
                events.sum { |e| choice(e, choices[e["key"]])&.fetch("points", 0).to_i }
          most = checks.sum { |c| c["points"].to_i } + events.sum { |e| Array(e["choices"]).map { |c| c["points"].to_i }.max.to_i }
          { points: got, of: most, percent: most.zero? ? 0 : (got * 100.0 / most).round }
        end

        # Per method: each element it covers, where it is in the product, and the simulations that show it.
        def coverage(list = scenarios)
          list.group_by { |s| s["method"] }.transform_values do |group|
            group.flat_map { |s| Array(s["covers"]).map { |c| c.merge("scenario" => s["title"], "checked" => Array(s["checks"]).any? { |k| k["element"] == c["element"] }) } }
          end
        end
      end
    end
  end
end
