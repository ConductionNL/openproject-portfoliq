# frozen_string_literal: true

module OpenProject
  module Planniq
    # How a project is doing, as the plant of the Project health widget shows it (OpProjectOverview): a score from 0 to
    # 100 out of its status, overdue work, money, milestones and open high risks, and the plant's state for it. Plain
    # Ruby; `facts` reads OpenProject and needs Rails.
    module ProjectHealth
      STATES = [[80, :thriving], [62, :healthy], [44, :thirsty], [26, :wilting], [0, :withered]].freeze
      STATUS = { on_track: 0, not_started: 5, requested: 5, finished: 0, at_risk: 22, off_track: 40, discontinued: 50 }.freeze

      module_function

      # facts: { status:, open:, overdue:, budget:, forecast:, slipped:, high_risks: } → { score:, state:, factors: [[key, penalty]] }
      def score(facts)
        factors = []
        factors << [:status, STATUS.fetch(facts[:status]&.to_sym, 10)]
        open = facts[:open].to_i
        share = open.zero? ? 0.0 : facts[:overdue].to_f / open
        factors << [:overdue, (share * 60).clamp(0, 25).round]
        budget = facts[:budget].to_f
        over = budget.positive? ? (facts[:forecast].to_f - budget) / budget : 0.0
        factors << [:money, (over * 100).clamp(0, 20).round]
        factors << [:milestones, (facts[:slipped].to_i * 6).clamp(0, 15)]
        factors << [:risks, (facts[:high_risks].to_i * 5).clamp(0, 15)]
        score = (100 - factors.sum { |_, p| p }).clamp(0, 100)
        { score:, state: state(score), factors: factors.select { |_, p| p.positive? }.sort_by { |_, p| -p } }
      end

      def state(score) = STATES.find { |limit, _| score >= limit }.last

      # The facts of a project and everything under it. Needs Rails.
      def facts(project, user, today: Date.today)
        ids = [project.id] + project.descendants.where(active: true).pluck(:id)
        open = ::WorkPackage.visible(user).where(project_id: ids).joins(:status).where(statuses: { is_closed: false })
        row = ProjectRows.build(ProjectRows.load(user:, archived: false, all: true))[:rows].find { |r| r[:id] == project.id }
        money = MoneyPages.figures([project.id])[project.id] || {}
        forecast = Money.forecast(money[:spent].to_f, money[:remaining].to_f, MoneyPages.rate)
        milestones = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { is_milestone: true }).where.not(due_date: nil)
        late_milestones = milestones.joins(:status).where(statuses: { is_closed: false }).where(due_date: ...today).count
        risk_ids = open.joins(:type).where(types: { name: "Risk" }).pluck(:id)
        ratings = DecidePages.send(:risk_values, risk_ids, Attributes.read)
        high = ratings.count { |_, r| r[:probability].to_i * r[:impact].to_i >= 15 }
        { status: row&.dig(:status_key), open: open.count, overdue: open.where(due_date: ...today).count,
          budget: money[:budget].to_f, forecast:, slipped: late_milestones, high_risks: high }
      end
    end
  end
end
