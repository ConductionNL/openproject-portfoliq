# frozen_string_literal: true

module Planniq
  # A project's Roadmaps (OpGantt): the roadmap of its releases and the month, with the Gantt chart beside them.
  class RoadmapsController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :show, :critical_path
    menu_item :planniq_roadmaps
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper

    def show
      @project = ::Project.visible.find(params[:project_id])
      return deny_access unless User.current.allowed_in_project?(:view_work_packages, @project)

      @tab = %w[gantt milestones calendar].include?(params[:tab].to_s) ? params[:tab].to_s : "roadmap"
      # Roadmap, Gantt and Milestones are Timelines' own, for this project and the projects under it (9 November 2026,
      # ADR 0039); a portfolio's Roadmap stays by program increment.
      if %w[gantt milestones].include?(@tab) || (@tab == "roadmap" && !OpenProject::Planniq::PiPages.portfolio?(@project))
        @timelines = OpenProject::Planniq::TimelinesPage.load(user: User.current, tab: @tab, offset: params[:offset].to_i.clamp(-24, 24), within: @project)
        return render(layout: "base")
      end
      @roadmap = OpenProject::Planniq::RoadmapPage.lanes(@project, User.current)
      # A portfolio's Roadmap is by program increment, its trains' roadmaps under its own (9 November 2026).
      @pi_roadmap = OpenProject::Planniq::PiRoadmap.for(@project, User.current) if @tab == "roadmap" && OpenProject::Planniq::PiPages.portfolio?(@project)
      layers = %w[items meetings] - Array(params[:hide])
      @month = OpenProject::Planniq::RoadmapPage.month(@project, User.current, month_of(params[:month]), layers:, mine: params[:mine].present?)
      render layout: "base"
    end

    # The items of the critical path, for the Gantt chart (thematiq's gantt.js).
    def critical_path
      project = ::Project.visible.find(params[:project_id])
      return deny_access unless User.current.allowed_in_project?(:view_work_packages, project)

      render json: OpenProject::Planniq::CriticalPath.for_project(project, User.current)
    end

    private

    def month_of(value)
      value.present? ? Date.parse("#{value}-01") : Date.today
    rescue Date::Error
      Date.today
    end
  end
end
