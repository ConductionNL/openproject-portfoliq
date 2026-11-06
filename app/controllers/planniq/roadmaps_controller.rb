# frozen_string_literal: true

module Planniq
  # A project's Roadmaps (OpGantt): the roadmap of its releases and the month, with the Gantt chart beside them.
  class RoadmapsController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :show
    menu_item :planniq_roadmaps
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper

    def show
      @project = ::Project.visible.find(params[:project_id])
      deny_access and return unless User.current.allowed_in_project?(:view_work_packages, @project)

      @tab = params[:tab].to_s == "calendar" ? "calendar" : "roadmap"
      @roadmap = OpenProject::Planniq::RoadmapPage.lanes(@project, User.current)
      layers = %w[items meetings] - Array(params[:hide])
      @month = OpenProject::Planniq::RoadmapPage.month(@project, User.current, month_of(params[:month]), layers:, mine: params[:mine].present?)
      render layout: "base"
    end

    private

    def month_of(value)
      value.present? ? Date.parse("#{value}-01") : Date.today
    rescue Date::Error
      Date.today
    end
  end
end
