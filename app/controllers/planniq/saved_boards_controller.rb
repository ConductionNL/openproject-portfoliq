# frozen_string_literal: true

module Planniq
  # Boards built and saved on the global Boards page (10 November 2026, ADR 0039): New board and Save as new board create
  # one, Save keeps the scope, columns and swimlanes you changed on it, Delete takes it off. Only its owner changes it.
  class SavedBoardsController < ::ApplicationController
    before_action :require_login
    before_action :find_board, only: %i[update destroy]
    no_authorization_required! :create, :update, :destroy

    def create
      record = SavedBoard.new(user: User.current, name: params[:name].to_s.strip, **settings, shared: params[:shared] == "1", favourite: params[:favourite] == "1")
      if record.save
        redirect_to work_package_boards_path(tab: record.tab)
      else
        flash[:error] = record.errors.full_messages.to_sentence
        redirect_to work_package_boards_path
      end
    end

    def update
      attrs = settings
      attrs[:favourite] = params[:favourite] == "1" if params.key?(:favourite)
      @record.update!(attrs)
      redirect_to work_package_boards_path(tab: @record.tab)
    end

    def destroy
      @record.destroy
      redirect_to work_package_boards_path(tab: "boards")
    end

    private

    def find_board
      @record = SavedBoard.where(user_id: User.current.id).find(params[:id])
    end

    def settings
      { scope: params[:scope].to_s.match?(/\A(all|mine|p\d+)\z/) ? params[:scope].to_s : "all",
        columns_by: SavedBoard::BY.include?(params[:columns_by].to_s) ? params[:columns_by].to_s : "status",
        lanes: SavedBoard::LANES.include?(params[:lanes].to_s) ? params[:lanes].to_s : "none" }
    end
  end
end
