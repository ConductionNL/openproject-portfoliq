# frozen_string_literal: true

module Planniq
  # The global Timelines page (change timelines) and the person's what-if scenarios. Only projects the person can
  # see; a scenario never changes a project's dates.
  class TimelinesController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :index, :create_scenario, :destroy_scenario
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

    def destroy_scenario
      TimelineScenario.where(user_id: User.current.id, id: params[:id]).delete_all
      redirect_to planniq_timelines_path(tab: "capacity")
    end
  end
end
