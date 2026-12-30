# frozen_string_literal: true

module Planniq
  # The global Timelines page (change timelines) and the person's what-if scenarios. Only projects the person can
  # see; a scenario changes no dates until it is applied, and then only where the person may edit work items.
  class TimelinesController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :index, :create_scenario, :destroy_scenario, :apply_scenario
    menu_item :planniq_timelines
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper

    def index
      tab = OpenProject::Planniq::Timeline::TABS.include?(params[:tab].to_s) ? params[:tab].to_s : "roadmap"
      @scenarios = TimelineScenario.where(user_id: User.current.id).order(:name).to_a
      @scenario = @scenarios.find { |s| s.id.to_s == params[:scenario].to_s }
      @timelines = OpenProject::Planniq::TimelinesPage.load(user: User.current, tab:, offset: params[:offset].to_i.clamp(-24, 24), scenario: @scenario)
      render layout: "base"
    end

    def create_scenario
      scenario = TimelineScenario.find_or_initialize_by(user_id: User.current.id, name: params[:name].to_s.strip.presence || t("planniq.timelines.scenario"))
      project = ::Project.visible.find_by(id: params[:project_id])
      scenario.shifts = scenario.shifts.merge(project.id.to_s => params[:days].to_i) if project
      if scenario.save
        redirect_to planniq_timelines_path(tab: "capacity", scenario: scenario.id)
      else
        flash[:error] = scenario.errors.full_messages.to_sentence
        redirect_to planniq_timelines_path(tab: "capacity")
      end
    end

    # Moves the open work of each project by the scenario's days, where this person may edit work items. Until now a
    # scenario changed nothing.
    def apply_scenario
      scenario = TimelineScenario.find_by!(user_id: User.current.id, id: params[:id])
      moved = OpenProject::Planniq::TimelinesPage.apply!(scenario, User.current)
      flash[:notice] = t("planniq.timelines.applied", name: scenario.name, count: moved)
      redirect_to planniq_timelines_path(tab: "gantt"), status: :see_other
    end

    def destroy_scenario
      TimelineScenario.where(user_id: User.current.id, id: params[:id]).delete_all
      redirect_to planniq_timelines_path(tab: "capacity")
    end
  end
end
