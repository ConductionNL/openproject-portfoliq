# frozen_string_literal: true

module Planniq
  # A person's widgets on a project's Overview (OpProjectOverview): order, sizes and removals from the widget grid,
  # and widgets added from Add widget. Only their own layout, on a project they can see.
  class ProjectWidgetsController < ::ApplicationController
    before_action :require_login
    before_action :find_visible_project
    no_authorization_required! :layout, :add

    def layout
      record = ProjectLayout.for(User.current, @project)
      record.layout = OpenProject::Planniq::ProjectWidgets.normalise(params.permit(layout: %i[key size title tail]).to_h.fetch("layout", []))
      record.save!
      head :no_content
    end

    def add
      record = ProjectLayout.for(User.current, @project)
      current = OpenProject::Planniq::ProjectWidgets.layout_for(User.current, @project)
      keys = Array(params[:keys]).map(&:to_s)
      # mode=set: the picker's Close keeps exactly the ticked widgets (a project's Overview); else the ticked ones are added.
      current = current.select { |w| keys.include?(w["key"]) } if params[:mode] == "set"
      offered = OpenProject::Planniq::ProjectWidgets.offered(OpenProject::Planniq::ProjectWidgets.traits(@project))
      record.layout = OpenProject::Planniq::ProjectWidgets.add(current, keys & offered)
      record.save!
      redirect_to project_path(@project, anchor: "project-widgets")
    end

    private

    def find_visible_project
      @project = ::Project.visible(User.current).find_by(identifier: params[:project_id]) || ::Project.visible(User.current).find_by(id: params[:project_id])
      render_404 unless @project
    end
  end
end
