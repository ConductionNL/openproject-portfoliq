# frozen_string_literal: true

module Planniq
  # The global Wiki page and Share minutes (change meetings-wiki-news). Minutes are shared by the meeting's author,
  # or whoever may edit meetings and the wiki of its project.
  class CollaborateController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :wiki, :share_minutes
    menu_item :planniq_wiki, only: :wiki
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper
    helper ::Planniq::HomeHelper

    def wiki
      @planniq_wikis = OpenProject::Planniq::CollaboratePages.wikis(User.current)
      render "planniq/wiki/index", layout: "base"
    end

    def share_minutes
      meeting = ::Meeting.visible.find(params[:id])
      project = meeting.project
      allowed = meeting.author_id == User.current.id ||
                (User.current.allowed_in_project?(:edit_meetings, project) && User.current.allowed_in_project?(:edit_wiki_pages, project))
      deny_access and return unless allowed

      result = OpenProject::Planniq::CollaboratePages.share_minutes!(meeting, User.current)
      flash[:notice] = t("planniq.meetings.shared", count: result[:made].length)
      redirect_to project_wiki_path(project, result[:page])
    end
  end
end
