# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The phases or stages of each way of working, on OpenProject 17's own project life cycle (change
    # project-overview, ADR 0025). OpenProject keeps the phase definitions globally and a project switches on the ones
    # it uses; planniq adds the waterfall stages of the twin next to OpenProject's PM² phases and switches on the right
    # ones for a project's way of working. No parallel model.
    module LifeCycle
      PM2 = %w[Initiating Planning Executing Closing].freeze
      STAGES = %w[Initiation Design Build Test Closing].freeze
      PRINCE2 = ["Pre-project", "Initiation stage", "Delivery stage", "Final delivery stage"].freeze
      # The gate at the end of each phase, in the twin's words (OpProjectPm2, OpProjectWaterfall).
      GATES = {
        "Initiating" => "Ready for planning", "Planning" => "Ready for executing", "Executing" => "Ready for closing",
        "Initiation" => "Project brief approved", "Design" => "Design approved", "Build" => "Ready for test",
        "Test" => "Acceptance", "Closing" => "Closed",
        "Pre-project" => "Project brief approved", "Initiation stage" => "Initiation documentation approved",
        "Delivery stage" => "End stage approved", "Final delivery stage" => "Project closed"
      }.freeze
      BY_WAY = { pm2: PM2, pm2agile: PM2, pmflex: PM2, pmbok: PM2, waterfall: STAGES, hybrid: STAGES, prince2: PRINCE2 }.freeze

      class << self
        def phases_for(way)
          BY_WAY.fetch(way&.to_sym, [])
        end

        # Spreads phases evenly from start to finish: [[name, start, finish], ...]. Plain Ruby.
        def spread(names, start:, finish:)
          return [] if names.empty? || start.nil? || finish.nil? || finish < start

          days = (finish - start).to_i + 1
          names.each_with_index.map do |name, index|
            from = start + (days * index / names.length)
            to = start + (days * (index + 1) / names.length) - 1
            [name, from, to]
          end
        end

        # Phases in the order they run: by start date, then by their way's order, then by the definition's place. A
        # way's stages can share a definition with another way's phases (Closing), so the place alone does not give
        # their order, and a new project's phases have no dates yet.
        def order_key(phase)
          name = phase.definition&.name
          rank = STAGES.index(name) || PM2.index(name) || PRINCE2.index(name) || STAGES.length
          [phase.start_date || Date.new(9999, 12, 31), rank, phase.definition&.position.to_i]
        end

        # The phase a date falls in, or nil: phases are { name:, start:, finish: }.
        def current(phases, today: Date.today)
          phases.find { |phase| phase[:start] && phase[:finish] && today >= phase[:start] && today <= phase[:finish] }
        end

        # The definitions planniq needs, made when missing (OpenProject seeds the PM² phases itself). Needs Rails.
        def seed_definitions!
          color = ::Color.first
          (PM2 + STAGES + PRINCE2).uniq.each_with_index do |name, index|
            existing = ::Project::PhaseDefinition.find_by(name:)
            # OpenProject's own PM² phases come without gate names; planniq only fills a gate that is not set.
            existing.update!(finish_gate: true, finish_gate_name: GATES[name]) if existing && existing.finish_gate_name.blank?
            next if existing

            ::Project::PhaseDefinition.create!(name:, color:, position: ::Project::PhaseDefinition.maximum(:position).to_i + index + 1,
                                               finish_gate: true, finish_gate_name: GATES[name])
          end
        end

        # Switches on the phases of a way of working for a project, with dates when start and finish are given.
        def activate!(project, way, start: nil, finish: nil)
          names = phases_for(way)
          return if names.empty?

          seed_definitions!
          dates = spread(names, start:, finish:).to_h { |name, from, to| [name, [from, to]] }
          ::Project::PhaseDefinition.find_each do |definition|
            phase = ::Project::Phase.find_or_initialize_by(project:, definition:)
            phase.active = names.include?(definition.name)
            phase.start_date, phase.finish_date = dates[definition.name] if dates[definition.name]
            phase.save!(validate: false)
          end
        end
      end
    end
  end
end
