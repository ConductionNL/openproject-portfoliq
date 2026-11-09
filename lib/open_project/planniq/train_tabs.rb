# frozen_string_literal: true

module OpenProject
  module Planniq
    # A release train's tabs (9 November 2026, ADR 0039), as the twin's train page (op-agile.js): the ART backlog
    # (the features and enablers of all its teams by WSJF, per team), predictability per PI (actual against planned
    # business value of the PI objectives, per team), the team cadence (each team's sprints inside the PI's
    # iterations, a sprint that crosses an iteration's end marked) and the rules the train switches on. Needs Rails.
    module TrainTabs
      RULES = %w[blocked epic_done late_dependency wip sprint_end].freeze
      KEY = "train_rules"

      module_function

      def backlog(project, user, team_id: nil)
        teams = PiPages.teams(project)
        ids = team_id.present? ? teams.select { |t| t.id.to_s == team_id.to_s }.map(&:id) : teams.map(&:id)
        ids |= [project.id] if team_id.blank?
        list = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { name: %w[Feature Enabler] })
                            .includes(:status, :project, :type).to_a
        values = DecidePages.send(:wsjf_values, list.map(&:id), Attributes.read)
        rows = list.map do |wp|
          v = values[wp.id] || {}
          { wp:, value: v[:value], time: v[:time], risk: v[:risk], size: v[:size], score: Decide.wsjf(v[:value], v[:time], v[:risk], v[:size]) }
        end
        { teams:, team_id: team_id.presence, rows: rows.sort_by { |r| [r[:wp].status&.is_closed ? 1 : 0, -(r[:score] || -1)] } }
      end

      def predictability(project, user)
        pis = ::Planniq::ProgramIncrement.where(project:).order(:start_date).to_a
        objectives = PiPages.send(:objectives, user, PiPages.send(:scope_ids, project))
        teams = objectives.map { |o| o[:team] }.compact.uniq.sort
        rows = pis.map do |pi|
          inside = objectives.select { |o| (d = o[:wp].due_date) && d >= pi.start_date && d <= pi.end_date }
          { pi:, all: Pi.predictability(inside), teams: teams.to_h { |t| [t, Pi.predictability(inside.select { |o| o[:team] == t })] } }
        end
        { pis:, teams:, rows:, objectives: }
      end

      def cadence(project, today: Date.today)
        pi = ::Planniq::ProgramIncrement.current_for(project, today:)
        return { pi: nil, rows: [] } unless pi

        its = pi.iteration_list
        rows = PiPages.teams(project).map do |team|
          sprints = PiPages.send(:sprints_of, team).select { |s| s[:finish] && s[:start] && s[:finish] >= pi.start_date && s[:start] <= pi.end_date }
          marked = sprints.map { |s| s.merge(off: its.none? { |it| it[:finish] == s[:finish] } && its.any? { |it| s[:start] <= it[:finish] && s[:finish] > it[:finish] }) }
          { team:, sprints: marked, off: marked.any? { |s| s[:off] } }
        end
        { pi:, iterations: its, rows:, scale: { from: pi.start_date, to: pi.end_date } }
      end

      def rules(project)
        Attributes.read.fetch(KEY, {}).to_h.fetch(project.id.to_s, {}).to_h
      end

      def save_rules!(project, on)
        settings = Attributes.read
        all = settings.fetch(KEY, {}).to_h
        all[project.id.to_s] = RULES.to_h { |r| [r, on.include?(r)] }
        settings[KEY] = all
        Setting.plugin_openproject_planniq = settings
      end
    end
  end
end
