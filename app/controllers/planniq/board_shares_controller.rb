# frozen_string_literal: true

module Planniq
  # Share a default board with people (12 November 2026, ADR 0039): add someone in a role, change a role or take
  # someone off. The board is shared as it is now; it shows under Shared with you in their Saved menu.
  class BoardSharesController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :create

    def create
      tab = BoardShare::TABS.include?(params[:tab].to_s) ? params[:tab].to_s : "all"
      query = params[:query].to_s.first(1000)
      mine = BoardShare.where(from_user_id: User.current.id, tab:, query:)
      if (uid = params[:add_user].to_s).match?(/\A\d+\z/) && (user = ::User.active.find_by(id: uid)) && user != User.current
        share = mine.find_or_initialize_by(user:)
        share.update!(role: SavedBoardMember::ROLES.include?(params[:role].to_s) ? params[:role].to_s : "view")
      end
      params.fetch(:roles, {}).each do |id, role|
        share = mine.find_by(user_id: id.to_i)
        next unless share

        role.to_s == "remove" ? share.destroy : share.update!(role: SavedBoardMember::ROLES.include?(role.to_s) ? role.to_s : share.role)
      end
      redirect_to "/boards?#{[query.presence, ("tab=#{tab}" unless tab == "all"), "share=1"].compact.join("&")}"
    end
  end
end
