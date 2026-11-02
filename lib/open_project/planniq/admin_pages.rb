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
        def types
          known = ::Type.includes(:color).index_by(&:name)
          { groups: Admin::TYPES.map { |group, rows| [group, rows.map { |row| { row:, type: known[row.first] } }] }, count: Admin.type_count }
        end
      end
    end
  end
end
