# frozen_string_literal: true

module Planniq
  # Delivery (change delivery): global Delivery, a project's Delivery with its tabs, and a work item's Development
  # with Start work. Who may see a project's work items sees its delivery; who may edit them starts work, writes test
  # cases and records results; a project administrator links the repository.
  class DeliveryController < ::ApplicationController
    before_action :require_login
    before_action :find_project, only: %i[show link_repo add_case start_run record run_pipeline create_plan destroy_plan]
    before_action :find_work_package, only: %i[development start_work]
    no_authorization_required! :index, :show, :link_repo, :add_case, :start_run, :record, :run_pipeline, :create_plan, :destroy_plan, :development, :start_work
    menu_item :planniq_delivery, only: :index
    menu_item :planniq_project_delivery, only: :show
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper

    def index
      @parents = ::Project.visible.where(workspace_type: %w[program portfolio]).order(:name).to_a
      @parent = @parents.find { |p| p.id == params[:parent].to_i }
      load_overview
      render layout: "base"
    end

    def show
      return deny_access unless User.current.allowed_in_project?(:view_work_packages, @project)

      # Every project's Delivery is the global one for the project and the projects under it, in its own menu
      # (9 November 2026, ADR 0039); its overview's tabs are ?part=. A project's own repository pages are ?tab=.
      if params[:tab].blank?
        @parent = @project
        @in_project = true
        load_overview
        return render(:index, layout: "base")
      end

      @tab = OpenProject::Planniq::Delivery::TABS.include?(params[:tab].to_s) ? params[:tab].to_s : "code"
      @data = OpenProject::Planniq::DeliveryPages.tab(@project, @tab, User.current)
      @can_edit = User.current.allowed_in_project?(:edit_work_packages, @project)
      render layout: "base"
    end

    def link_repo
      return deny_access unless User.current.allowed_in_project?(:edit_project, @project)

      OpenProject::Planniq::DeliveryPages.link_repo!(@project, params[:repo])
      redirect_to planniq_project_delivery_path(@project, tab: "code")
    end

    def add_case
      return deny_access unless can_edit?

      TestCase.create!(project: @project, suite: params[:suite].to_s.strip.presence || "General", title: params[:title].to_s.strip, steps: params[:steps].to_s)
      redirect_to planniq_project_delivery_path(@project, tab: "tests")
    end

    def create_plan
      return deny_access unless can_edit?

      plan = TestPlan.new(project: @project, name: params[:name].to_s.strip, release: params[:release].presence, sign_off: params[:sign_off].presence,
                          sign_off_on: params[:sign_off_on].presence, suites: Array(params[:suites]).compact_blank)
      flash[:error] = plan.errors.full_messages.to_sentence unless plan.save
      redirect_to planniq_project_delivery_path(@project, tab: "tests")
    end

    def destroy_plan
      return deny_access unless can_edit?

      TestPlan.where(project: @project).find(params[:id]).destroy
      redirect_to planniq_project_delivery_path(@project, tab: "tests")
    end

    # Run pipeline: Forgejo starts the repository's workflow; its run shows under Runs.
    def run_pipeline
      return deny_access unless can_edit?

      name = OpenProject::Planniq::DeliveryPages.repo(@project)
      answer = name ? OpenProject::Planniq::DeliveryPages.run_pipeline!(name) : :no_workflow
      if answer == true
        flash[:notice] = t("planniq.delivery.pipelines.started")
      else
        flash[:error] = t("planniq.delivery.pipelines.not_started")
      end
      redirect_to planniq_project_delivery_path(@project, tab: "pipelines")
    end

    def start_run
      return deny_access unless can_edit?

      run = TestRun.create!(project: @project, name: params[:name].to_s.strip.presence || t("planniq.delivery.tests.manual_run"), source: "manual", user: User.current)
      redirect_to planniq_project_delivery_path(@project, tab: "tests", run: run.id)
    end

    # The result of one case in a manual run; a failure opens a bug.
    def record
      return deny_access unless can_edit?

      run = TestRun.where(project: @project).find(params[:run_id])
      test_case = TestCase.where(project: @project).find(params[:case_id])
      result = OpenProject::Planniq::DeliveryPages.record!(run, test_case, params[:state].to_s, params[:note].to_s)
      flash[:notice] = t("planniq.delivery.tests.bug_opened", id: result.bug.id) if result&.bug && params[:state] == "failed"
      redirect_to planniq_project_delivery_path(@project, tab: "tests", run: run.id)
    end

    def development
      @data = OpenProject::Planniq::DeliveryPages.development(@wp)
      render layout: "base"
    end

    def start_work
      return deny_access unless User.current.allowed_in_project?(:edit_work_packages, @wp.project)

      branch, error = OpenProject::Planniq::DeliveryPages.start_work!(@wp)
      if branch
        flash[:notice] = t("planniq.delivery.started", branch:)
      else
        flash[:error] = t("planniq.delivery.errors.#{error}", default: t("planniq.delivery.errors.unreachable"))
      end
      redirect_to planniq_development_path(@wp)
    end

    private

    # The global Delivery's figures, for all projects or those under @parent.
    def load_overview
      key = @in_project ? params[:part] : params[:tab]
      @tab = OpenProject::Planniq::Delivery::GLOBAL_TABS.include?(key.to_s) ? key.to_s : "overview"
      @overview = OpenProject::Planniq::DeliveryPages.overview(User.current, parent: @parent)
      @counts = OpenProject::Planniq::DeliveryPages.global_counts(@overview[:rows])
      @global = OpenProject::Planniq::DeliveryPages.global(@tab, @overview[:rows])
      @runs = @tab == "pipelines" ? OpenProject::Planniq::DeliveryPages.global_runs(@overview[:rows]) : []
    end

    def find_project
      @project = ::Project.visible.find(params[:project_id])
    end

    def find_work_package
      @wp = ::WorkPackage.visible.find(params[:id])
      @project = @wp.project
    end

    def can_edit? = User.current.allowed_in_project?(:edit_work_packages, @project)
  end
end
