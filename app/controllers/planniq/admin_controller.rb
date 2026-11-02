# frozen_string_literal: true

module Planniq
  # Administration (change administration): the standard roles in five groups with what each may do and a copy to a
  # custom role, and the work item types in five groups. Administrators only.
  class AdminController < ::ApplicationController
    layout "admin"
    before_action :require_admin
    menu_item :planniq_admin_roles, only: %i[roles copy_role]
    menu_item :planniq_admin_types, only: :types

    def roles
      @roles = OpenProject::Planniq::AdminPages.roles
      @open = params[:role].to_i
    end

    def copy_role
      role = ::ProjectRole.find(params[:id])
      copy = OpenProject::Planniq::AdminPages.copy!(role)
      flash[:notice] = t("planniq.admin.roles.copied", name: copy.name)
      redirect_to planniq_admin_roles_path(role: copy.id)
    end

    def types
      @types = OpenProject::Planniq::AdminPages.types
    end
  end
end
