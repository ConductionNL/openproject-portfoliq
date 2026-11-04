# frozen_string_literal: true

module Planniq
  # The actions of a row of the product backlog (change boards-backlogs-teams, OpBacklogs): Move to top, the Ready
  # state and Split into stories. Through OpenProject's services, so journals and permissions stay OpenProject's.
  class BacklogItemsController < ::ApplicationController
    before_action :find_project_and_item, except: :move
    no_authorization_required! :top, :ready, :split, :move

    # The ticked rows into a sprint, or back to the product backlog without one.
    def move
      @project = ::Project.visible.find(params[:project_id])
      deny_access and return unless User.current.allowed_in_project?(:manage_sprint_items, @project)

      sprint = params[:sprint_id].present? ? ::Sprint.find_by(id: params[:sprint_id], project: @project) : nil
      items = ::WorkPackage.visible.where(project: @project, id: Array(params[:ids]))
      failed = items.reject { |item| ::WorkPackages::UpdateService.new(user: User.current, model: item).call(sprint_id: sprint&.id).success? }
      back(failed.empty? ? t("planniq.agile.moved", count: items.length, to: sprint&.name || t("planniq.agile.product_backlog")) : t("planniq.agile.not_moved", count: failed.length))
    end

    def top
      deny_access and return unless User.current.allowed_in_project?(:manage_sprint_items, @project)

      ordered = ::WorkPackage.where(project: @project, sprint_id: nil).order_by_position.order(:id).pluck(:id)
      ([@item.id] + (ordered - [@item.id])).each_with_index do |id, index|
        ::WorkPackage.where(id:).update_all(position: index + 1)
      end
      back(t("planniq.agile.moved_to_top", subject: @item.subject))
    end

    def ready
      field = OpenProject::Planniq::AgilePages.ready_field
      return back(t("planniq.agile.no_ready_field")) unless field

      now = @item.custom_value_for(field)&.value.to_s.in?(%w[1 t true])
      result = ::WorkPackages::UpdateService.new(user: User.current, model: @item).call(custom_field_values: { field.id => now ? "0" : "1" })
      back(result.success? ? t("planniq.agile.ready_changed") : result.errors.full_messages.to_sentence)
    end

    def split
      deny_access and return unless User.current.allowed_in_project?(:manage_sprint_items, @project)

      parts = OpenProject::Planniq::Agile.split_points(@item.story_points, params[:count])
      type = ::Type.where(id: @project.project_types.select(:type_id)).find_by(name: "User story") || @item.type
      made = parts.each_with_index.map do |points, i|
        ::WorkPackages::CreateService.new(user: User.current).call(
          project: @project, type:, parent: @item, story_points: points,
          subject: t("planniq.agile.split_subject", subject: @item.subject, part: i + 1, of: parts.length)
        )
      end
      failed = made.reject(&:success?)
      back(failed.empty? ? t("planniq.agile.split_done", count: parts.length) : failed.flat_map { |r| r.errors.full_messages }.uniq.to_sentence)
    end

    private

    def find_project_and_item
      @project = ::Project.visible.find(params[:project_id])
      @item = ::WorkPackage.visible.where(project: @project).find(params[:id])
    end

    def back(message)
      flash[:notice] = message
      redirect_to project_backlogs_backlog_path(@project)
    end
  end
end
