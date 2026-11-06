# frozen_string_literal: true

module OpenProject
  module Planniq
    # Administration in the running OpenProject (change administration): seeds the standard roles with their
    # permissions, copies one to a custom role, and loads the Roles and Types pages. The rules are in Admin.
    # Needs Rails.
    module AdminPages
      class << self
        # The standard roles, made with their permissions when missing. A role of that name that exists keeps its
        # own permissions. Safe to run again.
        def seed!
          existing = OpenProject::AccessControl.permissions.map(&:name)
          Admin::ROLES.each_value do |roles|
            roles.each do |name, _ways, keys|
              next if ::ProjectRole.exists?(name:)

              ::ProjectRole.create!(name:, permissions: Admin.op_permissions(keys, existing), position: ::Role.maximum(:position).to_i + 1)
            end
          end
        end

        # A custom role with the permissions of a standard one.
        def copy!(role)
          copy = ::ProjectRole.new(name: Admin.copy_name(role.name, ::Role.pluck(:name)), permissions: role.permissions,
                                   position: ::Role.maximum(:position).to_i + 1)
          copy.save!
          copy
        end

        # The Roles page: { groups: [[group, [{ role:, ways:, keys:, members: }]]], custom: [roles], total: }.
        def roles
          by_name = ::ProjectRole.all.index_by(&:name)
          holders = ::MemberRole.joins(member: :principal).where(role_id: by_name.values.map(&:id))
                                .pluck(:role_id, Arel.sql("users.firstname || ' ' || users.lastname")).group_by(&:first)
                                .transform_values { |rows| rows.map(&:last).uniq }
          groups = Admin::ROLES.map do |group, list|
            [group, list.filter_map do |name, ways, keys|
              role = by_name[name] || next
              { role:, ways:, keys:, holders: holders[role.id] || [] }
            end]
          end
          custom = by_name.values.reject { |r| Admin.standard?(r.name) || r.builtin != ::Role::NON_BUILTIN }.sort_by(&:name)
          { groups:, custom:, holders:, total: Admin::ALL.length }
        end

        # The Types page: per group its types, and the OpenProject type of each name (colour, id), when it exists.
        # The types made under Administration, with the statuses of their workflow.
        def custom_types
          ::Planniq::CustomType.includes(type: :color).order(:id).map do |custom|
            ids = custom.type.default_variant.own_workflows.pluck(:new_status_id).uniq
            { custom:, type: custom.type, statuses: ::Status.where(id: ids).order(:position).pluck(:name), used: ::WorkPackage.where(type_id: custom.type_id).count }
          end
        end

        # Takes a type out of its projects, which OpenProject asks first, and deletes it: true when it is gone.
        def delete_type!(type)
          ::Type.transaction do
            ::Project.reflect_on_association(:project_types).klass.where(type_id: type.id).delete_all
            ::Type.find(type.id).destroy.present? || raise(ActiveRecord::Rollback)
          end
          !::Type.exists?(type.id)
        end

        # Makes a type through OpenProject's own service, with the workflow of the type it starts from, in the projects
        # that have that type: { type: } or { error: }.
        def create_type!(user, name:, color_id:, source:, details:)
          call = ::WorkPackageTypes::CreateService.new(user:).call(name:, color_id: color_id.presence, copy_workflow_from: source&.id.to_s, enabled_in_new_projects: true)
          return { error: call.errors.full_messages.to_sentence } unless call.success?

          type = call.result
          custom = ::Planniq::CustomType.new(details.merge(type:))
          unless custom.save
            type.destroy
            return { error: custom.errors.full_messages.to_sentence }
          end
          link = ::Project.reflect_on_association(:project_types).klass
          source&.projects&.pluck(:id)&.each { |project_id| link.find_or_create_by!(project_id:, type_id: type.id) }
          { type: }
        end

        def types
          known = ::Type.includes(:color).index_by(&:name)
          { custom: custom_types, groups: Admin::TYPES.map { |group, rows| [group, rows.map { |row| { row:, type: known[row.first] } }] }, count: Admin.type_count }
        end
      end
    end
  end
end
