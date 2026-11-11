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
      # Share changes only who sees it (11 November 2026); Save changes the board itself.
      attrs = params.key?(:columns_by) ? settings : {}
      attrs[:favourite] = params[:favourite] == "1" if params.key?(:favourite)
      attrs[:shared] = params[:shared] == "1" if params.key?(:shared)
      @record.update!(attrs)
      redirect_to work_package_boards_path(tab: @record.tab)
    end

    def destroy
      @record.destroy
      redirect_to work_package_boards_path
    end

    private

    def find_board
      @record = SavedBoard.where(user_id: User.current.id).find(params[:id])
    end

    def settings
      { scope: params[:scope].to_s.match?(/\A(all|mine|p\d+)\z/) ? params[:scope].to_s : "all",
        cards: OpenProject::Planniq::BoardFields::CARDS.include?(params[:cards].to_s) ? params[:cards].to_s : "items",
        row_style: params[:row_style].to_s == "bar" ? "bar" : "side", dependencies: params[:deps].to_s == "1",
        columns_by: SavedBoard::BY.include?(params[:columns_by].to_s) ? params[:columns_by].to_s : "status",
        lanes: SavedBoard::LANES.include?(params[:lanes].to_s) ? params[:lanes].to_s : "none", filters: }
    end

    # The filter of the board: per facet the values switched off, as the page sends them (JSON).
    def filters
      raw = JSON.parse(params[:filters].to_s.presence || "{}")
      out = raw.is_a?(Hash) ? raw.to_h { |k, v| [k.to_s.first(60), Array(v).map { |x| x.to_s.first(120) }.first(100)] }.first(20).to_h : {}
      # Hidden columns and rows (11 November 2026).
      out["__columns"] = params[:hide_cols].to_s.split("|").compact_blank.first(100) if params[:hide_cols].present?
      out["__rows"] = params[:hide_rows].to_s.split("|").compact_blank.first(100) if params[:hide_rows].present?
      out
    rescue JSON::ParserError
      {}
    end
  end
end
