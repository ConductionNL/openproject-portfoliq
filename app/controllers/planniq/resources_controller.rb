# frozen_string_literal: true

module Planniq
  # Resource management (change resources): capacity across projects, Allocate with its fit check, and a person's own
  # availability and time off. Allocating is for who manages a project's members; availability is each person's own.
  class ResourcesController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :index, :allocate, :availability, :update_availability, :add_time_off, :remove_time_off
    menu_item :planniq_resources
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper
    helper ::Planniq::HomeHelper

    def index
      deny_access and return unless OpenProject::Planniq::ResourcesPage.allowed?(User.current)

      @resources = OpenProject::Planniq::ResourcesPage.load(User.current)
      @projects = allocatable_projects
      render layout: "base"
    end

    # Checks the fit first; with confirm it saves, also when the person does not fit (the warning stays on the page).
    def allocate
      project = allocatable_projects.find { |p| p.id.to_s == params[:project_id].to_s }
      principal = ::Principal.where(type: %w[User PlaceholderUser]).find_by(id: params[:principal_id])
      deny_access and return unless project && principal

      from = params[:from].presence && Date.parse(params[:from])
      to = params[:to].presence && Date.parse(params[:to])
      hours = params[:hours].to_f
      fit = OpenProject::Planniq::ResourcesPage.fit(principal, project, hours:, from:, to:)
      if params[:confirm] == "1"
        record = Allocation.new(principal:, project:, hours:, from_date: from, to_date: to, role: params[:role].presence)
        if record.save
          flash[:notice] = fit[:fits] ? t("planniq.resources.allocated", name: principal.name) : t("planniq.resources.allocated_over", name: principal.name)
        else
          flash[:error] = record.errors.full_messages.to_sentence
        end
        return redirect_to(planniq_resources_path)
      end

      @fit = fit.merge(principal:, project:, hours:, from:, to:)
      @resources = OpenProject::Planniq::ResourcesPage.load(User.current)
      @projects = allocatable_projects
      render :index, layout: "base"
    rescue Date::Error
      flash[:error] = t("planniq.resources.bad_date")
      redirect_to planniq_resources_path
    end

    def availability
      @availability = Availability.for(User.current)
      @time_off = TimeOff.where(user: User.current).where(to_date: Date.today..).order(:from_date).to_a
      render layout: "base"
    end

    def update_availability
      record = Availability.for(User.current)
      record.assign_attributes(contract_hours: params[:contract_hours].to_f, preferred_hours: params[:preferred_hours].presence&.to_f,
                               max_on_one: params[:max_on_one].presence&.to_i, note: params[:note].presence)
      if record.save
        flash[:notice] = t("planniq.resources.saved")
      else
        flash[:error] = record.errors.full_messages.to_sentence
      end
      redirect_to planniq_availability_path
    end

    def add_time_off
      record = TimeOff.new(user: User.current, from_date: params[:from].presence && Date.parse(params[:from]),
                           to_date: params[:to].presence && Date.parse(params[:to]), note: params[:note].presence)
      flash[:error] = record.errors.full_messages.to_sentence unless record.save
      redirect_to planniq_availability_path
    rescue Date::Error
      flash[:error] = t("planniq.resources.bad_date")
      redirect_to planniq_availability_path
    end

    def remove_time_off
      TimeOff.where(user: User.current, id: params[:id]).delete_all
      redirect_to planniq_availability_path
    end

    private

    def allocatable_projects
      scope = ::Project.visible.active.order(:name)
      User.current.admin? ? scope.to_a : scope.to_a.select { |p| User.current.allowed_in_project?(:manage_members, p) }
    end
  end
end
