# frozen_string_literal: true

module Planniq
  # The Goals page, a goal's page, an owner's check-in and a key result's current value (change goals). Goals and key
  # results are work items, so who sees and changes them is OpenProject's: a check-in by the goal's owner or whoever
  # may edit it, a measure through OpenProject's update service.
  class GoalsController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :index, :show, :check_in, :measure
    menu_item :planniq_goals
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper
    helper ::Planniq::GoalsHelper

    def index
      tab = OpenProject::Planniq::Goals::TABS.include?(params[:tab].to_s) ? params[:tab].to_s : "goals"
      @goals = OpenProject::Planniq::GoalsPage.load(User.current, tab)
      render layout: "base"
    end

    def show
      wp = ::WorkPackage.visible.find(params[:id])
      return redirect_to(work_package_path(wp)) unless OpenProject::Planniq::GoalsPage.goal?(wp)

      @goal = OpenProject::Planniq::GoalsPage.goal(wp, User.current)
      render layout: "base"
    end

    def check_in
      wp = ::WorkPackage.visible.find(params[:id])
      allowed = wp.assigned_to_id == User.current.id || User.current.allowed_in_project?(:edit_work_packages, wp.project)
      deny_access and return unless allowed && OpenProject::Planniq::GoalsPage.goal?(wp)

      record = CheckIn.new(work_package: wp, user: User.current, date: Date.today, status: params[:status], text: params[:text].presence)
      if record.save
        flash[:notice] = t("planniq.goals.checked_in")
      else
        flash[:error] = record.errors.full_messages.to_sentence
      end
      redirect_to planniq_goal_path(wp)
    end

    def measure
      kr = ::WorkPackage.visible.find(params[:id])
      field = OpenProject::Planniq::Attributes.read["kr_current_field"]
      result = ::WorkPackages::UpdateService.new(user: User.current, model: kr).call(custom_field_values: { field => params[:current].to_s })
      if result.success?
        flash[:notice] = t("planniq.goals.measured", subject: kr.subject)
      else
        flash[:error] = result.errors.full_messages.to_sentence
      end
      redirect_to planniq_goal_path(kr.parent_id || kr.id)
    end
  end
end
