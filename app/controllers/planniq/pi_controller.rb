# frozen_string_literal: true

module Planniq
  # PI planning of a train (change trains-and-pi): the grid of teams and iterations, the PI planner, the sprint
  # changes, the confidence vote and the RTE's decision on a sprint change.
  class PiController < ::ApplicationController
    before_action :find_train
    no_authorization_required! :index, :vote, :create_change, :approve, :decline
    menu_item :planniq_pi
    # A release train's Team cadence is its Iterations in the menu (16 November 2026, design-system ADR 0039).
    current_menu_item(:index) { |c| c.params[:tab] == "cadence" && OpenProject::Planniq::Attributes.kind_of(c.instance_variable_get(:@project)).to_s == "release_train" ? :planniq_iterations : :planniq_pi }
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper

    TABS = %w[planning planner changes].freeze
    # A train's own tabs, here and not on its Overview (9 November 2026, ADR 0039). A solution train has none.
    TRAIN_TABS = %w[backlog predictability cadence rules].freeze

    def index
      return portfolio if OpenProject::Planniq::PiPages.portfolio?(@project)

      @train_tabs = OpenProject::Planniq::Attributes.kind_of(@project) == :solution_train ? [] : TRAIN_TABS
      @tab = (TABS + @train_tabs).include?(params[:tab].to_s) ? params[:tab].to_s : "planning"
      @pis = ProgramIncrement.where(project: @project).order(:start_date).to_a
      @pi = @pis.find { |pi| pi.id.to_s == params[:pi].to_s } || ProgramIncrement.current_for(@project)
      pages = OpenProject::Planniq::PiPages
      @data = if @pi.nil? then nil
              elsif @tab == "planner" then pages.planner(@project, User.current, @pi)
              elsif @train_tabs.include?(@tab) then {}
              elsif @tab == "changes" then { changes: pages.changes(@project, @pi), sprints: change_sprints }
              else pages.planning(@project, User.current, @pi)
              end
      @rte = pages.rte?(@project, User.current)
      render layout: "base"
    end

    def vote
      pi = ProgramIncrement.find_by!(project: @project, id: params[:pi])
      record = ConfidenceVote.find_or_initialize_by(program_increment: pi, user: User.current)
      record.vote = params[:vote].to_i
      if record.save
        flash[:notice] = t("planniq.pi.voted", vote: record.vote)
      else
        flash[:error] = record.errors.full_messages.to_sentence
      end
      redirect_to planniq_pi_path(@project, pi: pi.id)
    end

    def create_change
      pi = ProgramIncrement.find_by!(project: @project, id: params[:pi])
      sprint = ::Sprint.where(project_id: OpenProject::Planniq::PiPages.teams(@project).map(&:id)).find(params[:sprint_id])
      return deny_access unless User.current.admin? || User.current.allowed_in_project?(:manage_sprint_items, sprint.project)

      change = SprintChange.new(program_increment: pi, sprint:, kind: params[:kind], days: params[:days].to_i,
                                reason: params[:reason].presence, requested_by: User.current)
      if change.valid?
        change.work_package = sprint_change_item(change)
        change.save!
        flash[:notice] = t("planniq.pi.change_asked", sprint: sprint.name)
      else
        flash[:error] = change.errors.full_messages.to_sentence
      end
      redirect_to planniq_pi_path(@project, pi: pi.id, tab: "changes")
    end

    def approve
      decide { |change| OpenProject::Planniq::PiPages.apply!(change, User.current) }
    end

    def decline
      decide { |change| change.update!(state: "declined", decided_by: User.current, decided_at: Time.current) }
    end

    private

    # PI planning across the release trains of a portfolio; voting and sprint changes stay on each train.
    def portfolio
      @plan = OpenProject::Planniq::PiPages.portfolio_plan(@project, User.current, name: params[:pi].presence)
      render "planniq/pi/portfolio", layout: "base"
    end

    def find_train
      @project = ::Project.visible.find(params[:project_id])
      pages = OpenProject::Planniq::PiPages
      planned_here = pages.train?(@project) || (action_name == "index" && pages.portfolio?(@project))
      deny_access unless planned_here && User.current.allowed_in_project?(:view_work_packages, @project)
    end

    def decide
      change = SprintChange.joins(:program_increment).where(planniq_program_increments: { project_id: @project.id }).find(params[:id])
      return deny_access unless OpenProject::Planniq::PiPages.rte?(@project, User.current)
      unless change.proposed?
        flash[:error] = t("planniq.pi.already_decided")
        return redirect_to(planniq_pi_path(@project, tab: "changes"))
      end

      yield change
      close_item(change)
      flash[:notice] = t("planniq.pi.decided.#{change.state}")
      redirect_to planniq_pi_path(@project, pi: change.program_increment_id, tab: "changes")
    end

    def change_sprints
      ::Sprint.where(project_id: OpenProject::Planniq::PiPages.teams(@project).map(&:id)).where(status: %w[active in_planning])
              .includes(:project).order(:start_date).to_a
    end

    # The sprint change as a work item of type Sprint change in the train, so it shows in the train's work and in
    # Decisions (change decisions-intake).
    def sprint_change_item(change)
      type = ::Type.find_by(name: "Sprint change")
      return nil unless type

      subject = t("planniq.pi.change_subject", kind: t("planniq.pi.kinds.#{change.kind}"), sprint: change.sprint.name,
                                               team: change.sprint.project.name)
      result = ::WorkPackages::CreateService.new(user: User.current).call(project: @project, type:, subject:, description: change.reason)
      result.success? ? result.result : nil
    end

    def close_item(change)
      closed = ::Status.where(is_closed: true).order(:position).first
      change.work_package&.update_columns(status_id: closed.id) if closed
    end
  end
end
