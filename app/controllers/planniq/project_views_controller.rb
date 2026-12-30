# frozen_string_literal: true

module Planniq
  # The views a person saves on Projects (OpProjects): a name and which filter values are switched off, in their own
  # preferences. They show as pills beside OpenProject's saved lists.
  class ProjectViewsController < ::ApplicationController
    KEY = :planniq_project_views
    MAX = 12

    before_action :require_login
    no_authorization_required! :create, :destroy

    def create
      views = OpenProject::Planniq::Preferences.read(User.current, KEY)
      name = params[:name].to_s.strip.first(60)
      if name.present? && views.length < MAX
        views += [{ "name" => name, "state" => params[:state].to_s.first(4000) }]
        OpenProject::Planniq::Preferences.write(User.current, KEY, views)
      end
      redirect_to projects_path(view: name.present? ? views.length - 1 : nil)
    end

    def destroy
      views = OpenProject::Planniq::Preferences.read(User.current, KEY)
      views.delete_at(params[:index].to_i)
      OpenProject::Planniq::Preferences.write(User.current, KEY, views)
      redirect_to projects_path
    end
  end
end
