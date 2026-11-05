# frozen_string_literal: true

require "csv"

module Planniq
  # Money and time (change money-and-time): Finances across projects, a project's hours and budget, and a portfolio's
  # lean budget. Costs only for who may see budgets; the lean budget is set by the portfolio's lead or an admin.
  class MoneyController < ::ApplicationController
    before_action :require_login
    before_action :find_project, except: :finances
    no_authorization_required! :finances, :show, :lean, :update_lean, :log, :submit_week, :decide_week
    menu_item :planniq_finances, only: :finances
    menu_item :planniq_money, only: %i[show lean]
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper
    helper ::Planniq::HomeHelper
    helper ::Planniq::MoneyHelper

    def finances
      @tab = %w[projects lean dashboards].include?(params[:tab].to_s) ? params[:tab].to_s : "projects"
      @finances = OpenProject::Planniq::MoneyPages.finances(User.current, year: year)
      @dashboard = OpenProject::Planniq::FinanceDashboardPage.load(@finances) if @tab == "dashboards"
      return send_data(finances_csv(@finances[:lines]), filename: "finances-#{year}.csv", type: "text/csv") if params[:export].present?

      render "planniq/money/finances", layout: "base"
    end

    def show
      deny_access and return unless User.current.allowed_in_project?(:view_time_entries, @project) || User.current.admin?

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

    def finances_csv(lines)
      CSV.generate do |csv|
        csv << %w[ID Name Budget Spent Forecast Left State]
        lines.each { |l| csv << [l[:id], l[:name], l[:budget], l[:spent], l[:forecast], l[:left], l[:state]] }
      end
    end

    # Hand in the week: its lead approves it or sends it back.
    def submit_week
      deny_access and return unless User.current.allowed_in_project?(:log_own_time, @project)

      OpenProject::Planniq::MoneyPages.submit_week!(@project, User.current, week_of(params[:week]))
      redirect_to planniq_money_path(@project, week: params[:week])
    end

    def decide_week
      deny_access and return unless OpenProject::Planniq::MoneyPages.approver?(@project, User.current)

      OpenProject::Planniq::MoneyPages.decide_week!(@project, User.current, params[:id], params[:outcome].to_s)
      redirect_to planniq_money_path(@project, tab: "approvals")
    end

    # Log time on a day of the week, on one of the project's work items.
    def log
      deny_access and return unless User.current.allowed_in_project?(:log_own_time, @project)

      result = OpenProject::Planniq::MoneyPages.log!(@project, User.current, id: params[:work_package_id], day: week_of(params[:day]),
                                                                              hours: params[:hours], comment: params[:comment])
      flash[:error] = result unless result == true
      redirect_to planniq_money_path(@project, week: params[:day])
    end

    def lean
      deny_access and return unless @project.workspace_type.to_s == "portfolio" && OpenProject::Planniq::MoneyPages.allowed?(User.current, @project)

      @lean = OpenProject::Planniq::MoneyPages.lean(@project, User.current, year: year)
      render "planniq/money/lean", layout: "base"
    end

    def update_lean
      data = OpenProject::Planniq::MoneyPages.lean(@project, User.current, year: year)
      deny_access and return unless data[:editable]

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
