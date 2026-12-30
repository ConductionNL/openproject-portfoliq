# frozen_string_literal: true

module OpenProject
  module Planniq
    # A simulation in OpenProject: a private project per person with the scenario's plan, a clock of its own, and what
    # the person did measured in that project (ADR 0041). The clock moves by moving the project's dates back, so "today"
    # is right on every page, and everyone on the server can be on a day of their own. Needs Rails.
    module SimulationRuns
      TYPES = %w[Task Milestone Risk Issue Decision].freeze
      MOVED = { ::WorkPackage => %i[start_date due_date], "::Project::Phase" => %i[start_date finish_date],
                "::Planniq::Stage" => %i[starts_on ends_on], ::Sprint => %i[start_date finish_date] }.freeze

      class << self
        def start!(scenario, user)
          DecidePages.seed!
          AgilePages.seed!
          today = Date.current
          # A start that fails leaves nothing behind.
          ::Planniq::SimRun.transaction do
            project = make_project(scenario, user)
            run = ::Planniq::SimRun.create!(user:, project:, scenario: scenario["key"], version: scenario["version"], day: 0, state: "running")
            Array(scenario["sprints"]).each do |row|
              sprint = ::Sprint.new(name: row["name"], project:, start_date: today + row["start"], finish_date: today + row["finish"], status: row["status"])
              sprint.save!(validate: false)
            end
            Array(scenario["plan"]).each { |row| add_item(project, user, row, today) }
            run
          end
        end

        # Moves the clock. Answers false while an event waits for an answer, or when the run is over.
        def advance!(run, days)
          scenario = run.scenario_data
          return false if run.finished? || Simulation.waiting(scenario, run.day, run.choices).any?

          upto = [run.day + days.to_i, scenario["length"].to_i].min
          moved = upto - run.day
          return false unless moved.positive?

          # All of it or none of it: a day must never be half moved.
          ::Planniq::SimRun.transaction do
            move_dates(run.project, moved)
            facts = facts_of(run.project)
            results = run.results.dup
            Simulation.due(scenario["checks"], run.day, upto).each do |check|
              results[check["key"]] = { "passed" => Simulation.passed?(check, facts), "value" => facts[check["fact"]], "day" => check["day"] }
            end
            Simulation.due(scenario["events"], run.day, upto).each { |event| add_event(run, event) }
            state = upto >= scenario["length"].to_i ? "finished" : "running"
            run.update!(day: upto, results:, state:, last_at: Time.current)
          end
          true
        end

        def choose!(run, key, choice_key)
          event = Array(run.scenario_data["events"]).find { |e| e["key"] == key.to_s }
          return false unless event && Simulation.choice(event, choice_key) && !run.choices.key?(key.to_s) && event["day"].to_i <= run.day

          run.update!(choices: run.choices.merge(key.to_s => choice_key.to_s), last_at: Time.current)
          true
        end

        def stop!(run)
          project = run.project
          run.destroy!
          project&.destroy
        end

        # Everything a check can ask about a project.
        def facts_of(project)
          scope = ::WorkPackage.where(project:)
          open = scope.joins(:status).where(statuses: { is_closed: false })
          by_type = ->(name) { open.joins(:type).where(types: { name: }) }
          sprints = ::Sprint.where(project:).order(:start_date).to_a
          ready = AgilePages.ready_values(project)
          stories = scope.joins(:type).where(types: { name: "User story" })
          { "risks" => by_type.call("Risk").count,
            # Nothing to measure is no pass: with no risks at all, nobody can say every risk has an owner.
            "risks_unowned" => (by_type.call("Risk").where(assigned_to_id: nil).count if by_type.call("Risk").exists?),
            "issues" => by_type.call("Issue").count,
            "changes" => scope.joins(:type).where(types: { name: "Change request" }).count,
            "decisions" => scope.joins(:type).where(types: { name: "Decision" }).count,
            "phases_dated" => ::Project::Phase.where(project:, active: true).where.not(start_date: nil, finish_date: nil).count,
            "overdue_open" => open.where(due_date: ...Date.current).count,
            "sprint_items" => sprints.first ? scope.where(sprint_id: sprints.first.id).count : 0,
            "sprint_items_later" => sprints[1] ? scope.where(sprint_id: sprints[1].id).count : 0,
            "points_in_sprints" => (scope.where(sprint_id: sprints.first.id).sum(:story_points).to_i if sprints.first && scope.where(sprint_id: sprints.first.id).exists?),
            "stories_ready" => stories.where(id: ready.keys).count,
            "links" => ::Relation.where(relation_type: "follows", from_id: scope.select(:id)).count }
        end

        # Everyone's runs, for the trainer.
        def overview
          ::Planniq::SimRun.includes(:user).order(updated_at: :desc).map do |run|
            { run:, scenario: run.scenario_data, score: run.scenario_data && Simulation.score(run.scenario_data, run.results, run.choices) }
          end
        end

        # Runs nobody touched for a month go, with their projects.
        def sweep!(now: Time.current)
          return 0 unless Simulation.server?

          stale = ::Planniq::SimRun.where(updated_at: ...(now - Simulation::STALE_DAYS.days)).to_a
          stale.each { |run| stop!(run) }
          stale.length
        end

        private

        def make_project(scenario, user)
          settings = Attributes.read
          name = "#{scenario['title']} (#{user.name})"
          project = ::Project.new(name:, identifier: "sim-#{scenario['key'].tr('_', '-')}-#{user.id}-#{SecureRandom.hex(3)}", workspace_type: "project", public: false, active: true)
          Attributes.assign(project, :way, scenario["way"], settings)
          Attributes.assign(project, :level, scenario["level"], settings)
          project.save!
          names = TYPES + Decide::DECISION_TYPES + (scenario["sprints"] ? ["User story"] : [])
          link = ::Project.reflect_on_association(:project_types).klass
          ::Type.where(name: names).each { |type| link.find_or_create_by!(project_id: project.id, type_id: type.id) }
          role = ::ProjectRole.find_by(name: "Project admin") || ::ProjectRole.find_by(builtin: 0)
          ::Member.create!(principal: user, project:, roles: [role])
          project
        end

        def add_item(project, user, row, today)
          item = new_item(project, user, row["type"], row["subject"])
          item.start_date = today + row["start"] if row["start"]
          item.due_date = today + row["finish"] if row["finish"]
          item.story_points = row["points"] if row["points"]
          item.save!(validate: false)
          item
        end

        # What happened lands on the person's desk as a plain task, never in a log: logging a risk, an issue or a change
        # is the person's own work, and what the checks measure.
        def add_event(run, event)
          item = new_item(run.project, run.user, "Task", event["title"])
          item.description = event["text"]
          item.start_date = Date.current
          item.due_date = Date.current + 5
          item.assigned_to = run.user
          item.save!(validate: false)
        end

        def new_item(project, user, type, subject)
          ::WorkPackage.new(project:, author: user, subject:, type: ::Type.find_by!(name: type), status: ::Status.default,
                            priority: ::IssuePriority.default)
        end

        def move_dates(project, days)
          MOVED.each do |model, columns|
            model = model.constantize if model.is_a?(String)
            sql = columns.map { |column| "#{column} = #{column} - #{days.to_i}" }.join(", ")
            model.where(project_id: project.id).update_all(sql)
          end
        end
      end
    end
  end
end
