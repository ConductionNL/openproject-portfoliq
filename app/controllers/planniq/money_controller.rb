# frozen_string_literal: true

require "csv"

module Planniq
  # Money and time (change money-and-time): Finances across projects, a project's hours and budget, and a portfolio's
  # lean budget. Costs only for who may see budgets; the lean budget is set by the portfolio's lead or an admin.
  class MoneyController < ::ApplicationController
    before_action :require_login
    before_action :find_project, except: %i[finances report_setting add_contract add_invoice invoice_paid add_commitment commitment_invoiced]
    no_authorization_required! :report_setting, :finances, :show, :lean, :update_lean, :log, :submit_week, :decide_week, :add_contract, :add_invoice, :invoice_paid, :add_commitment, :commitment_invoiced
    menu_item :planniq_finances, only: :finances
    menu_item :planniq_money, only: %i[show lean]
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper
    helper ::Planniq::HomeHelper
    helper ::Planniq::MoneyHelper

    def finances
      @tab = %w[projects lean reports dashboards billing].include?(params[:tab].to_s) ? params[:tab].to_s : "projects"
      @planniq_all = User.current.admin? && params[:all].present?
      @finances = OpenProject::Planniq::MoneyPages.finances(User.current, year: year, all: @planniq_all)
      @report = OpenProject::Planniq::FinanceReports.run(params[:report], @finances, User.current) if @tab == "reports"
      if @tab == "reports"
        @report_settings = ReportSetting.includes(:owner).index_by(&:report)
        @may_set_reports = may_set_reports?
        ReportSetting.for(params[:report]).tap { |s| s.update!(last_run_at: Time.current) } if @report
      end
      if @tab == "dashboards"
        @dashboard = OpenProject::Planniq::FinanceDashboardPage.load(@finances, User.current)
        @saved = Dashboard.where(area: "finances").visible_to(User.current).includes(:user).order(:name).to_a
        @chosen = @saved.find { |d| d.id == params[:dashboard].to_i }
      end
      if @tab == "billing"
        @billing = OpenProject::Planniq::FinanceDashboardPage.billing(User.current)
        known = ::Project.where(id: @finances[:lines].map { |line| line[:id] }).to_a + OpenProject::Planniq::FinanceDashboardPage.billed_projects(User.current)
        @billing_projects = known.uniq.select { |project| may_bill?(project) }.sort_by(&:name)
      end
      return send_data(finances_csv(@finances[:lines]), filename: "finances-#{year}.csv", type: "text/csv") if params[:export].present?

      render "planniq/money/finances", layout: "base"
    end

    # A report's owner and how often it goes to them.
    def report_setting
      return deny_access unless may_set_reports? && OpenProject::Planniq::FinanceReports.key?(params[:report])

      setting = ReportSetting.for(params[:report])
      owner = ::User.active.find_by(id: params[:owner_id]) if params[:owner_id].present?
      setting.assign_attributes(owner:, schedule: params[:schedule].to_s)
      flash[:error] = setting.errors.full_messages.to_sentence unless setting.save
      redirect_to planniq_finances_path(tab: "reports", report: params[:report]), status: :see_other
    end

    def add_contract
      project = ::Project.find(params[:project_id])
      return deny_access unless may_bill?(project)

      contract = ::Planniq::Contract.new(project:, customer: params[:customer], kind: params[:kind], milestones: params[:milestones].to_i,
                                         value: params[:value], next_invoice: params[:next_invoice].presence)
      billing_answer(contract.save, contract.customer)
    end

    def add_invoice
      contract = ::Planniq::Contract.find(params[:contract_id])
      return deny_access unless may_bill?(contract.project)

      invoice = contract.invoices.new(number: params[:number].presence, issued_on: params[:issued_on], due_on: params[:due_on].presence, amount: params[:amount])
      billing_answer(invoice.save, invoice.number || t("planniq.money.billing.invoice"))
    end

    def invoice_paid
      invoice = ::Planniq::Invoice.find(params[:id])
      return deny_access unless may_bill?(invoice.contract.project)

      invoice.update!(paid_on: Date.today)
      billing_answer(true, invoice.number || t("planniq.money.billing.invoice"))
    end

    def add_commitment
      project = ::Project.find(params[:project_id])
      return deny_access unless may_bill?(project)

      order = ::Planniq::Commitment.new(project:, number: params[:number], supplier: params[:supplier], amount: params[:amount], expected: params[:expected].presence)
      billing_answer(order.save, order.number)
    end

    def commitment_invoiced
      order = ::Planniq::Commitment.find(params[:id])
      return deny_access unless may_bill?(order.project)

      order.update!(invoiced_on: Date.today)
      billing_answer(true, order.number)
    end

    def show
      return deny_access unless User.current.allowed_in_project?(:view_time_entries, @project) || User.current.admin?

      @tab = %w[hours team approvals budget].include?(params[:tab].to_s) ? params[:tab].to_s : "hours"
      @tab = "hours" if @tab == "budget" && !OpenProject::Planniq::MoneyPages.allowed?(User.current, @project)
      return send_data(hours_csv, filename: "hours-#{@project.identifier}.csv", type: "text/csv") if params[:export].present?

      @money = OpenProject::Planniq::MoneyPages.project(@project, User.current)
      @week = OpenProject::Planniq::MoneyPages.week(@project, User.current, day: week_of(params[:week]))
      render "planniq/money/show", layout: "base"
    end

    def hours_csv
      CSV.generate do |csv|
        csv << %w[Date Person Hours Comment]
        ::TimeEntry.visible(User.current).where(project: @project).includes(:user).order(spent_on: :desc).each do |entry|
          csv << [entry.spent_on, entry.user&.name, entry.hours, entry.comments]
        end
      end
    end

    def may_set_reports? = User.current.admin? || ::Project.allowed_to(User.current, :edit_budgets).exists?

    def may_bill?(project) = User.current.admin? || User.current.allowed_in_project?(:edit_budgets, project)

    def billing_answer(saved, name)
      if saved
        flash[:notice] = t("planniq.money.billing.saved", name:)
      else
        flash[:error] = t("planniq.money.billing.not_saved")
      end
      redirect_to planniq_finances_path(tab: "billing"), status: :see_other
    end

    def finances_csv(lines)
      CSV.generate do |csv|
        csv << %w[ID Name Budget Spent Forecast Left State]
        lines.each { |l| csv << [l[:id], l[:name], l[:budget], l[:spent], l[:forecast], l[:left], l[:state]] }
      end
    end

    # Hand in the week: its lead approves it or sends it back.
    def submit_week
      return deny_access unless User.current.allowed_in_project?(:log_own_time, @project)

      OpenProject::Planniq::MoneyPages.submit_week!(@project, User.current, week_of(params[:week]))
      redirect_to planniq_money_path(@project, week: params[:week])
    end

    def decide_week
      return deny_access unless OpenProject::Planniq::MoneyPages.approver?(@project, User.current)

      OpenProject::Planniq::MoneyPages.decide_week!(@project, User.current, params[:id], params[:outcome].to_s)
      redirect_to planniq_money_path(@project, tab: "approvals")
    end

    # Log time on a day of the week, on one of the project's work items.
    def log
      return deny_access unless User.current.allowed_in_project?(:log_own_time, @project)

      result = OpenProject::Planniq::MoneyPages.log!(@project, User.current, id: params[:work_package_id], day: week_of(params[:day]),
                                                                              hours: params[:hours], comment: params[:comment])
      flash[:error] = result unless result == true
      redirect_to planniq_money_path(@project, week: params[:day])
    end

    def lean
      return deny_access unless @project.workspace_type.to_s == "portfolio" && OpenProject::Planniq::MoneyPages.allowed?(User.current, @project)

      @lean = OpenProject::Planniq::MoneyPages.lean(@project, User.current, year: year)
      render "planniq/money/lean", layout: "base"
    end

    def update_lean
      data = OpenProject::Planniq::MoneyPages.lean(@project, User.current, year: year)
      return deny_access unless data[:editable]

      LeanBudget.transaction do
        lb = LeanBudget.find_or_initialize_by(project: @project, year:)
        lb.update!(amount: params[:amount].to_f)
        params.fetch(:guardrails, {}).to_unsafe_h.each do |label, amount|
          next unless data[:labels].include?(label)

          lb.guardrails.find_or_initialize_by(label:).update!(amount: amount.to_f)
        end
        params.fetch(:shares, {}).to_unsafe_h.each do |project_id, percent|
          train = data[:trains].find { |t| t.id.to_s == project_id.to_s } || next
          lb.train_shares.find_or_initialize_by(project: train).update!(percent: percent.to_f)
        end
      end
      flash[:notice] = t("planniq.money.saved")
      redirect_to planniq_lean_budget_path(@project, year:)
    rescue ActiveRecord::RecordInvalid => e
      flash[:error] = e.record.errors.full_messages.to_sentence
      redirect_to planniq_lean_budget_path(@project, year:)
    end

    private

    def week_of(value)
      value.present? ? Date.parse(value.to_s) : Date.today
    rescue Date::Error
      Date.today
    end

    def find_project
      @project = ::Project.visible.find(params[:project_id])
    end

    def year = (params[:year].presence || Date.today.year).to_i.clamp(2000, 2100)
  end
end
