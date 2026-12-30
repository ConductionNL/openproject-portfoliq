# frozen_string_literal: true

module Planniq
  # Sends an invited member of a project a new invitation (OpMembers).
  class MemberInvitesController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :resend

    def resend
      project = ::Project.visible.find(params[:project_id])
      return deny_access unless User.current.allowed_in_project?(:manage_members, project)

      user = ::Member.where(project:, entity_id: nil).find_by!(user_id: params[:user_id]).principal
      if user.is_a?(::User) && user.invited? && UserInvitation.reinvite_user(user.id).present?
        flash[:notice] = t("planniq.members.resent", name: user.name)
      else
        flash[:error] = t("planniq.members.not_resent", name: user.name)
      end
      redirect_to project_members_path(project)
    end
  end
end
