# frozen_string_literal: true

module Planniq
  # The rules a train switches on (9 November 2026, ADR 0039), from its Rules tab, for whoever may edit the project.
  class TrainRulesController < ::ApplicationController
    no_authorization_required! :update

    def update
      project = ::Project.visible.find(params[:project_id])
      return deny_access unless User.current.allowed_in_project?(:edit_project, project)

      OpenProject::Planniq::TrainTabs.save_rules!(project, Array(params[:rules]) & OpenProject::Planniq::TrainTabs::RULES)
      flash[:notice] = t("planniq.train_tabs.rules_saved")
      redirect_to planniq_pi_path(project, tab: "rules")
    end
  end
end
