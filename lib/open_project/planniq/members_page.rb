# frozen_string_literal: true

module OpenProject
  module Planniq
    # A project's Members as OpMembers draws them: pills per organisation, a table with organisation, roles, status and
    # the date they joined, and what a role allows. ?classic=1 keeps OpenProject's own list, where members are added
    # and their roles changed. The organisation comes from a user attribute named "Organisation".
    module MembersPage
      ORGANISATION = "Organisation"

      class << self
        def install!
          controller = ::MembersController
          return if controller.include?(Callbacks)

          controller.include(Callbacks)
          controller.helper(::Planniq::ProjectsHelper)
          controller.helper(::Planniq::AgileHelper)
        end

        def load(project, user, filter: nil, query: nil)
          members = ::Member.where(project:, entity_id: nil).includes(:principal, :roles).to_a.select { |m| m.principal.is_a?(::User) }
          organisations = organisations_of(members.map(&:principal_id))
          rows = members.map { |m| row(m, organisations) }.sort_by { |r| r[:user].name.to_s }
          named = rows.filter_map { |r| r[:organisation] }.tally
          shown = rows.select { |r| filter.blank? || (filter == "invited" ? r[:invited] : r[:organisation] == filter) }
          words = query.to_s.downcase.split
          shown = shown.select { |r| words.all? { |w| "#{r[:user].name} #{r[:organisation]}".downcase.include?(w) } }
          { rows: shown, total: rows.length, invited: rows.count { |r| r[:invited] }, organisations: named, filter:, query:,
            editable: user.allowed_in_project?(:manage_members, project) }
        end

        private

        def row(member, organisations)
          user = member.principal
          { member:, user:, organisation: organisations[user.id], roles: member.roles.map(&:name), invited: user.invited?, since: member.created_at.to_date }
        end

        def organisations_of(ids)
          field = ::UserCustomField.find_by(name: ORGANISATION)
          return {} unless field

          ::CustomValue.where(customized_type: "Principal", customized_id: ids, custom_field_id: field.id).where.not(value: [nil, ""]).pluck(:customized_id, :value).to_h
        end
      end

      module Callbacks
        def self.included(base)
          base.before_action :planniq_members, only: :index
        end

        private

        def planniq_members
          return if params[:classic].present? || !request.format.html? || !@project

          @planniq_members = MembersPage.load(@project, User.current, filter: params[:organisation], query: params[:q])
          render "planniq/members/index", layout: "base"
        end
      end
    end
  end
end
