# frozen_string_literal: true

module Planniq
  # The link of a shared board (11 November 2026, ADR 0039). As a flat page anyone with the link sees the board as its
  # owner sees it, read only, without an account. For contributors the link asks you to log in and adds you to the
  # board as someone who may edit it; you then see the work items you may see.
  class SharedBoardsController < ::ApplicationController
    skip_before_action :check_if_login_required, raise: false
    no_authorization_required! :show
    layout "only_logo"

    def show
      @board = SavedBoard.find_by(share_token: params[:token].to_s.presence || "-")
      return render_404 if @board.nil? || @board.link_mode == "off"
      return contributor if @board.link_mode == "members"

      owner = @board.user
      @flat = ::User.execute_as(owner) { flat_setup(owner) }
    end

    private

    def contributor
      return require_login unless User.current.logged?

      @board.members.find_or_create_by!(user: User.current) { |m| m.role = "edit" } unless @board.own?(User.current)
      redirect_to work_package_boards_path(tab: @board.tab)
    end

    def flat_setup(owner)
      pages = OpenProject::Planniq::AgilePages
      setup = pages.saved_setup(@board, ActionController::Parameters.new({}))
      if setup[:kind] == "projects"
        setup[:rows] = pages.unhidden(pages.projects_board(owner, all_kinds: true), setup)
      else
        setup[:cards] = pages.unhidden(pages.scoped(pages.cards(user: owner), setup[:scope], owner), setup)
        setup[:pairs] = pages.dependency_pairs(setup[:cards].map(&:id))
      end
      setup.merge(statuses: pages.status_order, status_ids: pages.status_ids)
    end
  end
end
