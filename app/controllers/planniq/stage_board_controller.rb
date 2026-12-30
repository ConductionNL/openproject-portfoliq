# frozen_string_literal: true

module Planniq
  # The stage board of classic work (10 November 2026, ADR 0039): a work package moves to Authorised, In progress,
  # Completed or Accepted, which sets the status of that state through OpenProject's service, so journals and
  # permissions stay OpenProject's. Answers 204 to the page's script, else goes back to the board.
  class StageBoardController < ::ApplicationController
    no_authorization_required! :update

    def update
      project = ::Project.visible.find(params[:project_id])
      wp = ::WorkPackage.visible.where(project_id: project.self_and_descendants.select(:id)).find(params[:id])
      return deny_access unless User.current.allowed_in_project?(:edit_work_packages, wp.project)

      state = OpenProject::Planniq::ClassicWork::STATES.find { |s| s.to_s == params[:state].to_s }
      # The first status of that state the workflow allows for this work package's type and the person's role.
      ok = state && OpenProject::Planniq::ClassicWork.statuses_for(state).any? do |status|
        ::WorkPackages::UpdateService.new(user: User.current, model: wp.reload).call(status:).success?
      end
      return head(ok ? :no_content : :unprocessable_entity) if request.xhr?

      flash[ok ? :notice : :error] = ok ? t("planniq.classic.moved", subject: wp.subject, state: t("planniq.classic.states.#{state}")) : t("planniq.classic.not_moved")
      redirect_back(fallback_location: project_work_package_boards_path(project), status: :see_other)
    end
  end
end
