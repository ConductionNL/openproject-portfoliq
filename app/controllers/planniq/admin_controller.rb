# frozen_string_literal: true

module Planniq
  # Administration (change administration): the standard roles in five groups with what each may do and a copy to a
  # custom role, and the work item types in five groups. Administrators only.
  class AdminController < ::ApplicationController
    layout "admin"
    before_action :require_admin
    menu_item :planniq_admin_roles, only: %i[roles copy_role]
    menu_item :planniq_admin_types, only: %i[types create_type update_type destroy_type]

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
      @editing = params[:edit].to_s == "new" ? ::Planniq::CustomType.new : ::Planniq::CustomType.find_by(id: params[:edit])
    end

    def create_type
      source = ::Type.find_by(id: params[:source])
      answer = OpenProject::Planniq::AdminPages.create_type!(User.current, name: params[:name].to_s.strip, color_id: params[:color_id], source:, details: details)
      if answer[:type]
        flash[:notice] = t("planniq.admin.types.saved", name: answer[:type].name)
        redirect_to planniq_admin_types_path
      else
        flash[:error] = answer[:error]
        redirect_to planniq_admin_types_path(edit: "new")
      end
    end

    def update_type
      custom = ::Planniq::CustomType.find(params[:id])
      saved = custom.update(details) && custom.type.update(name: params[:name].to_s.strip, color_id: params[:color_id].presence)
      flash[saved ? :notice : :error] = saved ? t("planniq.admin.types.saved", name: custom.type.name) : (custom.errors.full_messages + custom.type.errors.full_messages).to_sentence
      redirect_to planniq_admin_types_path
    end

    # Only a type made here, and only while no work item has it.
    def destroy_type
      custom = ::Planniq::CustomType.find(params[:id])
      type = custom.type
      if ::WorkPackage.exists?(type_id: type.id)
        flash[:error] = t("planniq.admin.types.in_use", name: type.name)
      elsif OpenProject::Planniq::AdminPages.delete_type!(type)
        flash[:notice] = t("planniq.admin.types.deleted", name: type.name)
      else
        flash[:error] = t("planniq.admin.types.not_deleted", name: type.name)
      end
      redirect_to planniq_admin_types_path
    end

    private

    def details
      { prefix: params[:prefix].to_s.strip.upcase, group: params[:group].to_s, what: params[:what].to_s.strip, under: params[:under].to_s.strip, holds: params[:holds].to_s.strip }
    end
  end
end
