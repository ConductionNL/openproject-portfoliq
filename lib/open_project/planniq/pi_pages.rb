# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The pages of trains and program increments (change trains-and-pi): a train's own page, PI planning with the
    # grid of teams and iterations, the PI planner with every team's sprints at their own dates, and the sprint
    # changes an RTE decides on. The rules are in Pi; this module loads from OpenProject. Needs Rails.
    module PiPages
      TRAINS = %i[solution_train release_train].freeze
      TEAMS = %i[scrum_team kanban_team].freeze
      OBJECTIVE = "PI objective"
      FEATURE_TYPES = ["Feature", "Capability", "Milestone", "Enabler"].freeze
      FIELDS = {
        "bv_field" => ["Business value", "int"], "actual_bv_field" => ["Actual business value", "int"],
        "committed_field" => ["Committed", "bool"], "roam_field" => ["ROAM", "list"]
      }.freeze

      class << self
        # The work item attributes of PI planning and the type PI objective, made when missing. Safe to run again.
        def seed!
          settings = Attributes.read
          ::Type.find_by(name: OBJECTIVE) || ::Type.create!(name: OBJECTIVE, position: ::Type.maximum(:position).to_i + 1, is_in_roadmap: true)
          FIELDS.each do |key, (name, format)|
            field = ::WorkPackageCustomField.find_by(id: settings[key]) || ::WorkPackageCustomField.find_by(name:, field_format: format) ||
                    ::WorkPackageCustomField.create!(name:, field_format: format, is_for_all: true, is_required: false, is_filter: true)
            Pi::ROAM.each_with_index { |value, i| field.custom_options.find_or_create_by!(value:) { |o| o.position = i + 1 } } if format == "list"
            # Every type, also the ones made after the field, such as PI objective.
            missing = ::TypeVariant.where.not(id: field.type_variant_ids).to_a
            field.type_variants << missing if missing.any?
            settings[key] = field.id
          end
          Setting.plugin_openproject_planniq = settings
          settings
        end

        def train?(project) = TRAINS.include?(Attributes.kind_of(project))

        # The PI objectives of a train and everything under it (Reports).
        def train_objectives(project, user) = objectives(user, scope_ids(project))

        # A train's own page: its PI and iteration, its teams with their sprint, PI objectives, features and milestones.
        def train(project, user, today: Date.today)
          pi = ::Planniq::ProgramIncrement.current_for(project, today:)
          iterations = pi ? pi.iteration_list : []
          kind = Attributes.kind_of(project)
          scope = scope_ids(project)
          {
            kind:, pi:, iterations:, iteration: Pi.iteration_of(today, iterations),
            stream: defined?(ValueStreams) ? ValueStreams.project_values([project.id])[project.id] : nil,
            teams: teams(project).map { |team| team_card(team, user) },
            trains: kind == :solution_train ? children_of_kind(project, [:release_train]) : [],
            objectives: objectives(user, scope),
            features: features(user, scope, pi, iterations, types: kind == :solution_train ? ["Capability"] : ["Feature", "Enabler"]),
            milestones: ::WorkPackage.visible(user).where(project_id: scope).joins(:type).where(types: { is_milestone: true })
                                     .where(due_date: (pi&.start_date || today)..).includes(:project).order(:due_date).limit(8).to_a
          }
        end

        # PI planning: the grid, objectives, dependencies, the ROAM board and the confidence vote.
        def planning(project, user, pi)
          iterations = pi.iteration_list
          scope = scope_ids(project)
          team_list = teams(project)
          work = ::WorkPackage.visible(user).where(project_id: team_list.map(&:id)).joins(:type)
                              .where(types: { name: FEATURE_TYPES }).where(due_date: pi.start_date..pi.end_date).includes(:type, :status).to_a
          grid = team_list.map do |team|
            load = Pi.load(sprints_of(team), iterations)
            cells = iterations.to_h do |it|
              [it[:name], { load: load[it[:name]], items: work.select { |wp| wp.project_id == team.id && Pi.iteration_of(wp.due_date, iterations) == it[:name] } }]
            end
            { team:, cells: }
          end
          votes = ::Planniq::ConfidenceVote.where(program_increment: pi).includes(:user).to_a
          {
            pi:, iterations:, grid:, objectives: objectives(user, scope), dependencies: dependencies(user, scope),
            roam: roam(user, scope), confidence: Pi.confidence(votes.map(&:vote)), votes:,
            mine: votes.find { |v| v.user_id == user.id }&.vote
          }
        end

        def portfolio?(project) = Attributes.kind_of(project)&.to_sym == :portfolio

        # PI planning across a portfolio: one row per release train beneath it, in the PI of one name, with what each
        # plans per iteration, and the objectives, dependencies, risks and confidence of them all together.
        def portfolio_plan(project, user, name: nil)
          arts = children_of_kind(project, %i[release_train], deep: true)
          pis = ::Planniq::ProgramIncrement.where(project: arts).order(:start_date).to_a
          names = pis.map(&:name).uniq
          current = arts.filter_map { |art| ::Planniq::ProgramIncrement.current_for(art)&.name }.first
          chosen = names.include?(name) ? name : current || names.first
          rows = arts.map { |art| portfolio_row(art, user, pis.find { |pi| pi.project_id == art.id && pi.name == chosen }) }
          plans = rows.filter_map { |row| row[:plan] }
          { arts:, names:, name: chosen, iterations: plans.first&.dig(:iterations) || [], rows:,
            objectives: plans.flat_map { |plan| plan[:objectives] }, dependencies: plans.flat_map { |plan| plan[:dependencies] },
            roam: plans.flat_map { |plan| plan[:roam].to_a }.group_by(&:first).transform_values { |list| list.flat_map(&:last).uniq },
            confidence: Pi.confidence(plans.flat_map { |plan| plan[:votes].map(&:vote) }) }
        end

        # The PI planner: every team's sprints at their own dates on the PI's scale, and the dependencies.
        def planner(project, user, pi)
          scale = { from: pi.start_date, to: pi.end_date }
          rows = teams(project).map do |team|
            sprints = sprints_of(team).filter_map do |s|
              spot = Timeline.place(s[:start], s[:finish], scale)
              spot && s.merge(spot:)
            end
            { team:, sprints: }
          end
          { pi:, iterations: pi.iteration_list.map { |it| it.merge(spot: Timeline.place(it[:start], it[:finish], scale)) },
            rows:, dependencies: dependencies(user, scope_ids(project)), today: Timeline.spot(Date.today, scale) }
        end

        # The sprint changes of a PI with what each would do.
        def changes(project, pi)
          deps_by_sprint = sprint_dependencies(project)
          ::Planniq::SprintChange.where(program_increment: pi).includes(:sprint, :work_package, :requested_by, :decided_by)
                                 .order(created_at: :desc).to_a.map do |change|
            sprint = change.sprint
            note = ::Planniq::SprintNote.find_by(sprint_id: sprint.id)
            impact = Pi.change({ start: sprint.start_date, finish: sprint.finish_date, capacity: note&.capacity },
                               kind: change.kind, days: change.days, pi_end: pi&.end_date, dependencies: deps_by_sprint[sprint.id] || [])
            { change:, sprint:, team: sprint.project, impact:, items: sprint.work_packages.count }
          end
        end

        # Applies an approved change to the sprint's dates.
        def apply!(change, user)
          sprint = change.sprint
          impact = Pi.change({ start: sprint.start_date, finish: sprint.finish_date }, kind: change.kind, days: change.days)
          ::Sprint.transaction do
            sprint.update_columns(start_date: impact[:start], finish_date: impact[:finish], updated_at: Time.current)
            change.update!(state: "approved", decided_by: user, decided_at: Time.current)
          end
        end

        # Whether a person decides on a train's sprint changes: its lead (the RTE) or an administrator.
        def rte?(project, user)
          user.admin? || Attributes.lead_id(project) == user.id
        end

        def teams(project)
          children_of_kind(project, TEAMS, deep: true)
        end

        private

        # A release train in a portfolio's plan; no pi when it has none of that name yet.
        def portfolio_row(art, user, pi)
          return { art:, pi: nil, plan: nil, cells: {}, teams: teams(art).length } unless pi

          plan = planning(art, user, pi)
          cells = plan[:iterations].to_h do |it|
            parts = plan[:grid].map { |row| row[:cells][it[:name]] }
            planned = parts.sum { |cell| cell[:load][:planned].to_i }
            capacity = parts.sum { |cell| cell[:load][:capacity].to_i }
            [it[:name], { planned:, capacity:, state: capacity.positive? && planned > capacity ? :over : :ok, items: parts.flat_map { |cell| cell[:items] } }]
          end
          { art:, pi:, plan:, cells:, teams: plan[:grid].length }
        end

        def children_of_kind(project, kinds, deep: false)
          scope = deep ? project.descendants : project.children
          list = scope.where(active: true).order(:lft).to_a
          values = ProjectRows.attribute_values(list.map(&:id), Attributes.read)
          list.select { |p| kinds.include?(values.dig(p.id, :level)) }
        end

        def scope_ids(project) = [project.id] + project.descendants.where(active: true).pluck(:id)

        def team_card(team, user)
          sprint = ::Sprint.for_project(team).active.first
          note = sprint && ::Planniq::SprintNote.find_by(sprint_id: sprint.id)
          points = sprint ? Agile.sprint_points(sprint.work_packages_for(team).includes(:status).map { |wp| { points: wp.story_points, closed: wp.status&.is_closed } }) : nil
          members = ::Member.where(project: team, entity_id: nil).includes(:principal, :roles).to_a.select { |m| m.principal.is_a?(::User) }
          { team:, sprint:, goal: sprint&.goal_text_for(team), points:, capacity: note&.capacity,
            members: members.first(5), member_count: members.length, velocity: AgilePages.sprints(team)[:velocity] }
        end

        def sprints_of(team)
          list = ::Sprint.where(project: team).where.not(start_date: nil).order(:start_date).to_a
          notes = ::Planniq::SprintNote.where(sprint_id: list.map(&:id)).index_by(&:sprint_id)
          points = ::WorkPackage.where(sprint_id: list.map(&:id)).group(:sprint_id).sum(:story_points)
          list.map { |s| { id: s.id, name: s.name, start: s.start_date, finish: s.finish_date, planned: points[s.id].to_i, capacity: notes[s.id]&.capacity, status: s.status } }
        end

        def values(field_key, ids)
          id = Attributes.read[field_key]
          return {} if id.blank? || ids.empty?

          ::CustomValue.where(customized_type: "WorkPackage", customized_id: ids, custom_field_id: id).pluck(:customized_id, :value).to_h
        end

        def objectives(user, scope)
          list = ::WorkPackage.visible(user).where(project_id: scope).joins(:type).where(types: { name: OBJECTIVE }).includes(:project, :status).order(:project_id, :id).to_a
          ids = list.map(&:id)
          bv = values("bv_field", ids)
          actual = values("actual_bv_field", ids)
          committed = values("committed_field", ids)
          list.map do |wp|
            { wp:, team: wp.project&.name, planned: bv[wp.id].presence&.to_i, actual: actual[wp.id].presence&.to_i,
              committed: %w[1 t true].include?(committed[wp.id].to_s) }
          end
        end

        def features(user, scope, pi, iterations, types:)
          scope = ::WorkPackage.visible(user).where(project_id: scope).joins(:type).where(types: { name: types }).includes(:project, :status, :parent)
          scope = scope.where(due_date: pi.start_date..pi.end_date) if pi
          scope.order(:due_date).limit(40).to_a.map { |wp| { wp:, iteration: Pi.iteration_of(wp.due_date, iterations) } }
        end

        # Follows relations between work items of the train: slack from the providing sprint's real end.
        def dependencies(user, scope)
          visible = ::WorkPackage.visible(user).where(project_id: scope)
          ::Relation.where(relation_type: "follows", from_id: visible.select(:id), to_id: visible.select(:id)).includes(from: %i[project sprint], to: %i[project sprint])
                    .to_a.map do |relation|
            provider = relation.to
            needer = relation.from
            provider_end = provider.sprint&.finish_date || provider.due_date
            needed_by = needer.sprint&.start_date || needer.start_date || needer.due_date
            { provider:, needer:, provider_end:, needed_by:, **Pi.slack(provider_end, needed_by) }
          end
        end

        # { sprint_id => [{ name:, needed_by: }] }: what waits for the work of each sprint in a train.
        def sprint_dependencies(project)
          providers = ::WorkPackage.where(project_id: scope_ids(project)).where.not(sprint_id: nil).pluck(:id, :sprint_id).to_h
          ::Relation.where(relation_type: "follows", to_id: providers.keys).includes(from: :sprint).to_a
                    .group_by { |r| providers[r.to_id] }.transform_values do |list|
            list.map { |r| { name: r.from.subject, needed_by: r.from.sprint&.start_date || r.from.start_date || r.from.due_date } }
          end
        end

        def roam(user, scope)
          risks = ::WorkPackage.visible(user).where(project_id: scope).joins(:type).where(types: { name: "Risk" }).includes(:project, :status).to_a
          field = ::WorkPackageCustomField.find_by(id: Attributes.read["roam_field"])
          options = field ? field.custom_options.pluck(:id, :value).to_h : {}
          states = values("roam_field", risks.map(&:id)).transform_values { |v| options[v.to_i] }
          (Pi::ROAM + [nil]).to_h { |state| [state, risks.select { |r| states[r.id] == state }] }
        end
      end
    end
  end
end
