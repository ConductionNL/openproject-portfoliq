# frozen_string_literal: true

module OpenProject
  module Planniq
    # The tabs of the Projects page as OpProjects draws them (8 November 2026), like the tabs of Portfolios but about
    # projects: All (the list), Milestones, Phases and gates, Risks and issues, Budgets. Each tab reads the projects of
    # the list (the person's own, or all for an administrator who asks). The sorts are plain Ruby; `load` needs Rails.
    module ProjectTabs
      TABS = %w[all milestones phases risks budgets].freeze
      LIMIT = 100

      module_function

      def tab(param) = TABS.include?(param.to_s) ? param.to_s : "all"

      # Risks and issues, highest rating first, then the oldest: rows { score: }.
      def by_rating(rows) = rows.sort_by { |r| [-r[:score].to_i, r[:id].to_i] }

      # A phased project's place: the current phase (or the next one) and the gate it works towards. phases: hashes
      # { name:, start:, finish:, gate: } in order.
      def place(phases, today: Date.today)
        current = phases.find { |p| p[:start] && p[:finish] && (p[:start]..p[:finish]).cover?(today) } ||
                  phases.find { |p| p[:start] && p[:start] > today } || phases.last
        return nil unless current

        { phase: current[:name], at: phases.index(current) + 1, of: phases.length, gate: current[:gate], gate_on: current[:finish] }
      end

      # { tab => count } and the rows of the open tab. ids: the projects of the list.
      def load(user, ids, open, today: Date.today, all: false)
        data = {}
        data[:milestones] = milestones(user, ids, today) if open == "milestones"
        data[:phases] = phases(ids, today) if open == "phases"
        data[:risks] = risks(user, ids) if open == "risks"
        data[:budgets] = budgets(user, ids, all) if open == "budgets"
        data[:counts] = {
          "milestones" => milestone_scope(user, ids, today).count,
          "phases" => ::Project::Phase.where(project_id: ids, active: true).distinct.count(:project_id),
          "risks" => risk_scope(user, ids).count,
          "budgets" => ::Budget.where(project_id: ids).distinct.count(:project_id)
        }
        data
      end

      def milestone_scope(user, ids, today)
        ::WorkPackage.visible(user).where(project_id: ids).joins(:type, :status).where(types: { is_milestone: true })
                     .where(statuses: { is_closed: false }).where(due_date: today..)
      end

      def milestones(user, ids, today)
        milestone_scope(user, ids, today).includes(:project, :status).order(:due_date, :id).limit(LIMIT).to_a
      end

      # Projects past their last gate come last.
      def phases(ids, today)
        ::Project::Phase.where(project_id: ids, active: true).includes(:definition, :project).to_a.group_by(&:project).filter_map do |project, list|
          hashes = list.sort_by { |p| LifeCycle.order_key(p) }.map do |p|
            { name: p.definition.name, start: p.start_date, finish: p.finish_date, gate: p.definition.finish_gate ? p.definition.finish_gate_name : nil }
          end
          (at = place(hashes, today:)) && at.merge(project:)
        end.sort_by { |r| [r[:gate_on] && r[:gate_on] < today ? 1 : 0, r[:gate_on] || Date.new(9999), r[:project].name] }
      end

      def risk_scope(user, ids)
        ::WorkPackage.visible(user).where(project_id: ids).joins(:type, :status).where(types: { name: %w[Risk Issue] }).where(statuses: { is_closed: false })
      end

      def risks(user, ids)
        wps = risk_scope(user, ids).includes(:project, :type, :assigned_to).limit(LIMIT).to_a
        ratings = DecidePages.send(:risk_values, wps.map(&:id), Attributes.read)
        rows = wps.map do |wp|
          r = Decide.rating(ratings.dig(wp.id, :probability), ratings.dig(wp.id, :impact))
          { id: wp.id, wp:, score: r && r[:score], level: r && r[:level] }
        end
        by_rating(rows)
      end

      def budgets(user, ids, all)
        MoneyPages.finances(user, all:)[:lines].select { |l| ids.include?(l[:id]) && l[:budget].to_f.positive? }
      end
    end
  end
end
