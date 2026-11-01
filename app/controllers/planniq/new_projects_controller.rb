# frozen_string_literal: true

module Planniq
  # The first page of New project: what you create and the way of working (OpCreateProject). The rest is OpenProject's
  # own wizard, which this page sends the person to. See OpenProject::Planniq::NewProjectFlow.
  class NewProjectsController < ::ApplicationController
    before_action :require_login
    before_action :authorize_creation

    layout "no_menu"

    def new
      @choices = OpenProject::Planniq::WaysOfWorking::CHOICES
      @ways = OpenProject::Planniq::WaysOfWorking::WAYS
      @parents = ::Project.allowed_to(User.current, :add_subprojects).order(:name).to_a
      @parent_id = params[:parent_id]
    end

    def create
      flow = OpenProject::Planniq::NewProjectFlow
      wizard = flow.wizard_params(choice: params.require(:choice), way: params.require(:way),
                                  portfolio_level: params[:portfolio_level].presence || :portfolio,
                                  parent_id: params[:parent_id])
      session[flow::SESSION_KEY] = wizard.delete(:planniq_choice)
      redirect_to new_project_path(wizard)
    rescue ArgumentError, NoMatchingPatternError, ActionController::ParameterMissing
      flash[:error] = I18n.t("planniq.new_project.invalid")
      redirect_to planniq_new_project_path
    end

    private

    def authorize_creation
      allowed = User.current.allowed_globally?(:add_project) || ::Project.allowed_to(User.current, :add_subprojects).exists?
      render_403 unless allowed
    end
  end
end
