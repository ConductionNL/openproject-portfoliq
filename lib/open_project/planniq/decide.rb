# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Decisions, intake and logs (change decisions-intake, ADRs 0025, 0033, 0035; OpDecisions, OpIntake, OpLogs): a
    # decision's chain of approvers and what an outcome does to it, WSJF of a request, a risk's rating and heat map,
    # and how a phase gate moves a project into its next phase. Plain Ruby, tested without Rails; DecidePages loads.
    module Decide
      OUTCOMES = %w[approved changes rejected].freeze
      DECISION_TYPES = ["Decision", "Change request", "Sprint change", "Request"].freeze
      INTAKE = ["New", "Scoring", "Ready for decision", "Approved", "Rejected"].freeze
      LOGS = { "risks" => "Risk", "issues" => "Issue", "decisions" => "Decision", "changes" => "Change request" }.freeze
      WSJF_FIELDS = { "wsjf_value_field" => "Business value to users", "wsjf_time_field" => "Time criticality",
                      "wsjf_risk_field" => "Risk reduction", "wsjf_size_field" => "Job size" }.freeze
      RISK_FIELDS = { "probability_field" => "Probability", "impact_field" => "Impact" }.freeze

      class << self
        # A score of one to five as OpLogs' three bands.
        def band(score)
          case score.to_i
          when 0..2 then :low
          when 3 then :medium
          else :high
          end
        end

        # The step whose turn it is: the first pending one in order, or nil when the chain is done.
        def current(steps) = steps.sort_by { |s| s[:position] }.find { |s| s[:state] == "pending" }

        # The state of a whole chain: :pending, :approved (every step), :rejected or :changes (a step says so).
        def state(steps)
          return :rejected if steps.any? { |s| s[:state] == "rejected" }
          return :changes if steps.any? { |s| s[:state] == "changes" }
          return :approved if steps.any? && steps.all? { |s| s[:state] == "approved" }

          :pending
        end

        # An outcome of the person whose turn it is: the steps with that step decided, or nil when it is not their
        # turn or the outcome is unknown.
        def decide(steps, user_id, outcome)
          step = current(steps)
          return nil unless step && step[:user_id] == user_id && OUTCOMES.include?(outcome.to_s)

          steps.map { |s| s.equal?(step) ? s.merge(state: outcome.to_s) : s }
        end

        # Weighted shortest job first: cost of delay over job size, one decimal; nil until all four are filled.
        # A request's brief, from lines "Problem: ..." in its description, as OpIntake shows it: { rows: [[label, text]],
        # kind: "Project" or "Epic" from Becomes, next: the line Next }. Other lines are left alone.
        def brief(text)
          lines = text.to_s.lines.filter_map { |line| line.strip.match(/\A([A-Z][A-Za-z ]{1,20}): (.+)\z/)&.captures }
          kind = lines.find { |key, _| key == "Becomes" }&.last
          following = lines.find { |key, _| key == "Next" }&.last
          { rows: lines.reject { |key, _| %w[Becomes Next].include?(key) }, kind:, next: following }
        end

        def wsjf(value, time, risk, size)
          return nil if [value, time, risk, size].any?(&:nil?) || size.to_f <= 0

          ((value.to_f + time.to_f + risk.to_f) / size.to_f).round(1)
        end

        # A risk's rating, probability times impact (1 to 5 each), and its level.
        def rating(probability, impact)
          return nil if probability.nil? || impact.nil?

          score = probability.to_i * impact.to_i
          level = if score >= 15 then :high
                  elsif score >= 6 then :medium
                  else :low
                  end
          { score:, level: }
        end

        # The heat map: { [probability, impact] => count } over risks { probability:, impact: }.
        def heat_map(risks)
          risks.select { |r| r[:probability] && r[:impact] }.group_by { |r| [r[:probability].to_i, r[:impact].to_i] }.transform_values(&:length)
        end

        # The dates that move a project from the phase of a gate into the next one today: { gate_finish:, next_start: }.
        def through_gate(phases, gate_index, today: Date.today)
          return nil if gate_index.nil? || gate_index >= phases.length - 1

          { gate_finish: today - 1, next_start: today, next_finish: [phases[gate_index + 1][:finish], today].compact.max }
        end
      end
    end
  end
end
