# frozen_string_literal: true

module OpenProject
  module Planniq
    # The program board (9 November 2026, ADR 0039), as the twin's OpProgramBoard: one board for every train, shared
    # by Portfolios (Release trains) and the global Boards (Program board). A solution train first with its
    # capabilities, its release trains one step in, then the trains outside it; a band per train with its milestones
    # per iteration, a row per team with its features. A feature that waits for another (follows, blocks) is red.
    # Under it the dependencies on the board and the PI objectives. Needs Rails.
    module ProgramBoard
      module_function

      def load(user, today: Date.today)
        trains = trains_in_order
        pis = trains.to_h { |t| [t.id, ::Planniq::ProgramIncrement.current_for(t, today:)] }
        lead = pis.values.compact.first
        iterations = lead ? lead.iteration_list : []
        rows = []
        trains.each do |train|
          kind = Attributes.kind_of(train)
          indent = train.parent && trains.include?(train.parent) ? 1 : 0
          pi = pis[train.id] || lead
          its = pi ? pi.iteration_list : iterations
          scope = PiPages.send(:scope_ids, train)
          milestones = ::WorkPackage.visible(user).where(project_id: scope).joins(:type).where(types: { is_milestone: true })
                                    .where(due_date: (pi&.start_date || today)..(pi&.end_date || today + 120)).to_a
          rows << { band: true, project: train, kind:, indent:, pi:,
                    cells: column_names(iterations).map { |name| milestones.select { |m| Pi.iteration_of(m.due_date, its) == name }.map(&:subject) } }
          if kind == :solution_train
            caps = items(user, [train.id], %w[Capability], pi)
            rows << lane(train, :capabilities, caps, its, iterations, indent)
          else
            PiPages.teams(train).each { |team| rows << lane(team, :team, items(user, [team.id], %w[Feature Enabler], pi), its, iterations, indent) }
          end
        end
        scope = trains.flat_map { |t| PiPages.send(:scope_ids, t) }.uniq
        deps = PiPages.send(:dependencies, user, scope)
        waiting = deps.reject { |d| d[:state] == :planned }.map { |d| d[:needer].id }.to_set
        { iterations:, columns: column_names(iterations), rows:, dependencies: deps, waiting:,
          objectives: PiPages.send(:objectives, user, scope), pi: lead }
      end

      def column_names(iterations) = iterations.map { |it| it[:name] }

      def items(user, ids, types, pi)
        scope = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { name: types }).includes(:type, :status, :project)
        scope = scope.where(due_date: pi.start_date..pi.end_date) if pi
        scope.order(:due_date).to_a
      end

      def lane(project, kind, list, its, iterations, indent)
        { band: false, project:, kind:, indent:,
          cells: column_names(iterations).map { |name| list.select { |wp| Pi.iteration_of(wp.due_date, its) == name } } }
      end

      # Solution trains, each followed by its release trains, then the release trains outside them.
      def trains_in_order
        list = ::Project.visible.where(active: true).order(:lft).to_a
        values = ProjectRows.attribute_values(list.map(&:id), Attributes.read)
        solution = list.select { |p| values.dig(p.id, :level) == :solution_train }
        arts = list.select { |p| values.dig(p.id, :level) == :release_train }
        inside = solution.flat_map { |s| [s] + arts.select { |a| a.ancestors.include?(s) } }
        inside + (arts - inside)
      end
    end
  end
end
