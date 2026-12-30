# frozen_string_literal: true

module Planniq
  # Create work item from the green + in the top bar, as a dialog over the page you are on (9 November 2026, ADR 0039;
  # the twin's op-twin.js). options gives what a project offers: its types, the people who may be assigned, the
  # priorities and the work items that may be the parent (with their keys); create makes the work item through
  # OpenProject's own WorkPackages::CreateService, so its permissions, validations and the key all hold.
  class NewWorkItemsController < ::ApplicationController
    before_action :require_login
    before_action :find_project
    no_authorization_required! :options, :create

    def options
      render json: {
        types: project_types.map { |t| { id: t.id, name: t.name } },
        assignees: assignees.map { |u| { id: u.id, name: u.name } },
        priorities: ::IssuePriority.active.order(:position).map { |p| { id: p.id, name: p.name, default: p.is_default } },
        parents: parents.map { |wp| { id: wp.id, label: "#{OpenProject::Planniq::ItemKeys.of(wp)} #{wp.subject}", project: wp.project_id } },
        lead: assignees.find { |u| u.id == User.current.id }&.id
      }
    end

    def create
      return render(json: { errors: [t("planniq.new_work_item.no_permission")] }, status: :forbidden) unless User.current.allowed_in_project?(:add_work_packages, @project)

      result = ::WorkPackages::CreateService.new(user: User.current).call(**attributes)
      if result.success?
        wp = result.result
        render json: { id: wp.id, key: OpenProject::Planniq::ItemKeys.of(wp.reload), subject: wp.subject, project: @project.name, url: work_package_path(wp) }
      else
        render json: { errors: result.errors.full_messages }, status: :unprocessable_entity
      end
    end

    private

    def find_project
      @project = ::Project.visible.find(params[:project_id])
    rescue ActiveRecord::RecordNotFound
      render json: { errors: [t("planniq.new_work_item.no_project")] }, status: :not_found
    end

    # The work item types switched on in the project (Type.enabled_in: a project has no types method here).
    def project_types
      @project_types ||= ::Type.enabled_in(@project).order(:position).to_a
    end

    def assignees
      @assignees ||= ::Principal.possible_assignee(@project).where(type: "User").order(:lastname, :firstname).to_a
    rescue StandardError
      @assignees = @project.users.to_a
    end

    # The work items of the project and the projects above it, without risks, issues and decisions.
    def parents
      ids = @project.self_and_ancestors.pluck(:id)
      ::WorkPackage.visible.where(project_id: ids).joins(:type)
                   .where.not(types: { name: ["Risk", "Issue", "Decision", "Change request", "Impediment", "Retro action", "Service request"] })
                   .order(:id).limit(400).to_a
    end

    def attributes
      p = params.permit(:subject, :description, :type_id, :parent_id, :assigned_to_id, :priority_id, :start_date, :due_date)
      {
        project: @project, subject: p[:subject].to_s.strip, description: p[:description].to_s,
        type: project_types.find { |t| t.id == p[:type_id].to_i } || project_types.first,
        parent: p[:parent_id].present? ? ::WorkPackage.visible.find_by(id: p[:parent_id]) : nil,
        assigned_to: p[:assigned_to_id].present? ? assignees.find { |u| u.id == p[:assigned_to_id].to_i } : nil,
        priority: ::IssuePriority.find_by(id: p[:priority_id]) || ::IssuePriority.default,
        start_date: date(p[:start_date]), due_date: date(p[:due_date])
      }.compact
    end

    def date(text)
      text.present? ? Date.parse(text.to_s) : nil
    rescue Date::Error
      nil
    end
  end
end
