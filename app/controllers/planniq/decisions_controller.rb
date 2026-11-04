# frozen_string_literal: true

module Planniq
  # Decisions, Intake and a project's logs (change decisions-intake). Only the approver whose turn it is decides a
  # step; requested projects are decided by an administrator; scoring and moving a request is for who may edit it.
  class DecisionsController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :index, :show, :decide, :decide_request, :intake, :score, :move, :logs
    menu_item :planniq_decisions, only: %i[index show]
    menu_item :planniq_intake, only: :intake
    menu_item :planniq_logs, only: :logs
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper

    def index
      @tab = %w[mine others log requests].include?(params[:tab].to_s) ? params[:tab].to_s : "mine"
      @inbox = OpenProject::Planniq::DecidePages.inbox(User.current)
      render layout: "base"
    end

    def show
      wp = ::WorkPackage.visible.find(params[:id])
      @decision = OpenProject::Planniq::DecidePages.decision(wp)
      render layout: "base"
    end

    def decide
      wp = ::WorkPackage.visible.find(params[:id])
      state = OpenProject::Planniq::DecidePages.decide!(wp, User.current, params[:outcome].to_s, params[:comment].to_s)
      if state
        flash[:notice] = t("planniq.decisions.decided.#{state}")
      else
        flash[:error] = t("planniq.decisions.not_your_turn")
      end
      redirect_to planniq_decision_path(wp)
    end

    def decide_request
      project = ::Project.find(params[:project_id])
      deny_access and return unless OpenProject::Planniq::DecidePages.decides_request?(project.id, User.current)

      outcome = params[:outcome] == "rejected" ? "rejected" : "approved"
      OpenProject::Planniq::DecidePages.decide_request!(project, User.current, outcome)
      flash[:notice] = t("planniq.decisions.request_decided.#{outcome}", name: project.name)
      redirect_to planniq_decisions_path(tab: "requests")
    end

    def intake
      @intake = OpenProject::Planniq::DecidePages.intake(User.current)
      render layout: "base"
    end

    def score
      wp = ::WorkPackage.visible.find(params[:id])
      settings = OpenProject::Planniq::Attributes.read
      values = { "wsjf_value_field" => :value, "wsjf_time_field" => :time, "wsjf_risk_field" => :risk, "wsjf_size_field" => :size }
                 .to_h { |key, name| [settings[key], params[name].to_s] }
      result = ::WorkPackages::UpdateService.new(user: User.current, model: wp).call(custom_field_values: values)
      flash[result.success? ? :notice : :error] = result.success? ? t("planniq.intake.scored", subject: wp.subject) : result.errors.full_messages.to_sentence
      redirect_to planniq_intake_path
    end

    # Moves a request to another column; Ready for decision starts its chain with the portfolio's lead.
    def move
      wp = ::WorkPackage.visible.find(params[:id])
      deny_access and return unless User.current.allowed_in_project?(:edit_work_packages, wp.project)

      status = ::Status.find_by!(name: params[:status].to_s)
      deny_access and return unless OpenProject::Planniq::Decide::INTAKE.include?(status.name)

      changed = status.id != wp.status_id
      wp.update_columns(status_id: status.id, updated_at: Time.current)
      OpenProject::Planniq::WorkflowsPage.status_reached(wp) if changed
      if status.name == "Ready for decision" && !Approval.exists?(work_package: wp)
        portfolio = ([wp.project] + wp.project.ancestors.to_a).find { |p| p.workspace_type.to_s == "portfolio" }
        lead = portfolio && ::User.find_by(id: OpenProject::Planniq::Attributes.lead_id(portfolio))
        OpenProject::Planniq::DecidePages.chain!(wp, [lead || User.current])
      end
      redirect_to planniq_intake_path
    end

    def logs
      @project = ::Project.visible.find(params[:project_id])
      deny_access and return unless User.current.allowed_in_project?(:view_work_packages, @project)

      @tab = OpenProject::Planniq::Decide::LOGS.key?(params[:tab].to_s) ? params[:tab].to_s : "risks"
      @logs = OpenProject::Planniq::DecidePages.logs(@project, User.current)
      render layout: "base"
    end
  end
end
