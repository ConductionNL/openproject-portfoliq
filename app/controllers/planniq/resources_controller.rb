# frozen_string_literal: true

module Planniq
  # Resource management (change resources): capacity across projects, Allocate with its fit check, and a person's own
  # availability and time off. Allocating is for who manages a project's members; availability is each person's own.
  class ResourcesController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :index, :allocate, :availability, :update_availability, :add_time_off, :remove_time_off, :move_hours
    menu_item :planniq_resources
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper
    helper ::Planniq::HomeHelper

    def index
      return deny_access unless OpenProject::Planniq::ResourcesPage.allowed?(User.current)

      @resources = OpenProject::Planniq::ResourcesPage.load(User.current)
      @projects = allocatable_projects
      render layout: "base"
    end

    # Checks the fit first; with confirm it saves, also when the person does not fit (the warning stays on the page).
    def allocate
      project = allocatable_projects.find { |p| p.id.to_s == params[:project_id].to_s }
      principal = ::Principal.where(type: %w[User PlaceholderUser]).find_by(id: params[:principal_id])
      return deny_access unless project && principal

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

    # My hours (OpResources): the calendar of the person's logged and planned hours, the hours per project this month,
    # and their availability and time off; the tabs of Resource management above it.
    def availability
      @availability = Availability.for(User.current)
      @time_off = TimeOff.where(user: User.current).where(to_date: Date.today..).order(:from_date).to_a
      @calendar = OpenProject::Planniq::MyHours.calendar(User.current)
      @month = month_projects(User.current)
      resources = OpenProject::Planniq::ResourcesPage.load(User.current)
      @tab_counts = { "people" => resources[:people].length, "teams" => OpenProject::Planniq::ResourcesPage.teams(User.current, resources[:people], 0).length,
                      "unstaffed" => resources[:unstaffed].length, "roles" => resources[:roles].length }
      render layout: "base"
    end

    # A block dragged to another day in My hours: a time entry moves, planned hours become a shift.
    def move_hours
      result = OpenProject::Planniq::MyHours.move!(User.current, id: params[:id], to: params[:to])
      if result == true
        render json: { ok: true }
      else
        render json: { ok: false, error: t("planniq.resources.calendar.errors.#{result}") }, status: :unprocessable_entity
      end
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

    # [{ project:, logged:, allocated: }] for this month so far: hours logged, and the allocation's share of the month.
    def month_projects(user, today: Date.today)
      first = today.beginning_of_month
      logged = ::TimeEntry.where(user:, spent_on: first..today).group(:project_id).sum(:hours)
      allocations = Allocation.where(principal_id: user.id).where("to_date IS NULL OR to_date >= ?", first)
                              .map { |a| { project_id: a.project_id, hours: a.hours, from: a.from_date, to: a.to_date } }
      planned = OpenProject::Planniq::MyHours.spread(allocations, from: first, to: today).values
                                             .each_with_object(Hash.new(0.0)) { |day, sum| day.each { |id, h| sum[id] += h } }
      ids = (logged.keys + planned.keys).uniq
      ::Project.where(id: ids).order(:name).map { |p| { project: p, logged: logged[p.id].to_f.round(1), allocated: planned[p.id].to_f.round(1) } }
    end

    def allocatable_projects
      scope = ::Project.visible.active.order(:name)
      User.current.admin? ? scope.to_a : scope.to_a.select { |p| User.current.allowed_in_project?(:manage_members, p) }
    end
  end
end
