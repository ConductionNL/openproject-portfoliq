# frozen_string_literal: true

module Planniq
  # The first page of New project: what you create and the way of working (OpCreateProject). The rest is OpenProject's
  # own wizard, which this page sends the person to. See OpenProject::Planniq::NewProjectFlow.
  class NewProjectsController < ::ApplicationController
    before_action :require_login
    before_action :authorize_creation
    # OpenProject requires every action to say how it is authorised; authorize_creation does it here.
    authorization_checked! :new, :create

    layout "no_menu"

    def new
      @choices = OpenProject::Planniq::WaysOfWorking::CHOICES
      @ways = OpenProject::Planniq::WaysOfWorking::WAYS
      @parents = ::Project.allowed_to(User.current, :add_subprojects).order(:name).to_a
      @parent_id = params[:parent_id]
    end

    def create
      flow = OpenProject::Planniq::NewProjectFlow
      choice = { choice: params.require(:choice), way: params.require(:way),
                 portfolio_level: params[:portfolio_level].presence || :portfolio, parent_id: params[:parent_id] }
      refusal = flow.refusal(**choice)
      if refusal
        flash[:error] = I18n.t("planniq.hierarchy.#{refusal}")
        return redirect_to planniq_new_project_path(parent_id: params[:parent_id].presence)
      end

      wizard = flow.wizard_params(**choice)
      session[flow::SESSION_KEY] = wizard.delete(:planniq_choice)
      redirect_to wizard_path(wizard.delete(:workspace_type), wizard)
    rescue ArgumentError, NoMatchingPatternError, ActionController::ParameterMissing
      flash[:error] = I18n.t("planniq.new_project.invalid")
      redirect_to planniq_new_project_path
    end

    private

    # OpenProject's wizard of that workspace type: each type has its own route.
    def wizard_path(workspace_type, query)
      case workspace_type
      when "portfolio" then new_portfolio_path(query)
      when "program" then new_program_path(query)
      else new_project_path(query)
      end
    end

    def authorize_creation
      allowed = User.current.allowed_globally?(:add_project) || ::Project.allowed_to(User.current, :add_subprojects).exists?
      render_403 unless allowed
    end
  end
end
