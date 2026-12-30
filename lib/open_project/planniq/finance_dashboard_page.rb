# frozen_string_literal: true

module OpenProject
  module Planniq
    # What the Dashboards tab shows, from the lines of Finances and the hours and costs behind them. Needs Rails.
    module FinanceDashboardPage
      TOP = 6

      def self.load(finances, user, today: Date.today)
        lines = finances[:lines]
        ids = lines.map { |line| line[:id] }
        entries = hours(ids)
        months = FinanceDashboard.months(today)
        health = FinanceDashboard.health(lines)
        { lines:, health:, months: FinanceDashboard.per_month(entries, months), burn: FinanceDashboard.burn_up(entries, months),
          totals: FinanceDashboard.totals(lines), split: FinanceDashboard.split(lines), teams: FinanceDashboard.teams(lines),
          by_type: FinanceDashboard.top(entries.map { |e| e.merge(label: e[:type]) }, TOP),
          items: items(entries), people: FinanceDashboard.top(entries.map { |e| e.merge(label: e[:person]) }, TOP),
          invoicing: billing(user, today:)[:contracts] }
      end

      # Contracts with what is invoiced, paid, overdue and left to invoice, and the open commitments of these projects.
      def self.billing(user, today: Date.today)
        ids = billed_projects(user).map(&:id)
        contracts = ::Planniq::Contract.where(project_id: ids).includes(:project, :invoices).order(:id).map do |contract|
          list = contract.invoices.to_a
          invoiced = Billing.invoiced(list)
          { contract:, invoices: list, invoiced:, paid: Billing.paid(list), overdue: Billing.overdue(list, today:),
            to_invoice: Billing.to_invoice(contract, invoiced) }
        end
        { contracts:, commitments: ::Planniq::Commitment.open.where(project_id: ids).includes(:project).order(:id).to_a }
      end

      # A contract or order shows to whoever may see that project's budget, whether or not it has a budget line.
      def self.billed_projects(user)
        ids = ::Planniq::Contract.pluck(:project_id) + ::Planniq::Commitment.open.pluck(:project_id)
        ::Project.visible(user).where(id: ids.uniq).to_a.select { |project| MoneyPages.allowed?(user, project) }
      end

      def self.hours(ids)
        ::TimeEntry.where(project_id: ids).includes(:activity, :user).map do |entry|
          { on: entry.spent_on, cost: entry.costs.to_f.positive? ? entry.costs.to_f : entry.hours.to_f * MoneyPages.rate, label: entry.work_package_id,
            type: entry.activity&.name || "Other", person: entry.user&.name || "–", item: entry.work_package_id, project: entry.project_id, hours: entry.hours.to_f }
        end
      end

      def self.items(entries)
        top = FinanceDashboard.top(entries.select { |e| e[:item] }.map { |e| e.merge(label: e[:item]) }, TOP)
        known = ::WorkPackage.where(id: top.map(&:first)).index_by(&:id)
        top.filter_map { |id, cost| known[id] && [known[id], cost] }
      end
    end
  end
end
