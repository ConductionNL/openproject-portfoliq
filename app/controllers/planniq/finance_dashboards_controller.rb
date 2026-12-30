# frozen_string_literal: true

module Planniq
  # The saved dashboards of Finances (OpFinances): each is a name, who sees it and which widgets it shows.
  class FinanceDashboardsController < ::ApplicationController
    before_action :require_login
    before_action :find_dashboard, only: %i[update destroy]
    no_authorization_required! :create, :update, :destroy

    def create
      record = Dashboard.new(name: params[:name].to_s.strip, user: User.current, area: "finances", shared: params[:shared] == "1", layout: widgets)
      flash[:error] = record.errors.full_messages.to_sentence unless record.save
      redirect_to planniq_finances_path(tab: "dashboards", dashboard: record.id)
    end

    def update
      attrs = {}
      attrs[:shared] = params[:shared] == "1" if params.key?(:shared)
      attrs[:layout] = widgets if params.key?(:widgets)
      @record.update!(attrs)
      redirect_to planniq_finances_path(tab: "dashboards", dashboard: @record.id)
    end

    def destroy
      @record.destroy
      redirect_to planniq_finances_path(tab: "dashboards")
    end

    private

    def find_dashboard
      @record = Dashboard.where(area: "finances").visible_to(User.current).find(params[:id])
      deny_access unless @record.editable_by?(User.current)
    end

    def widgets
      keys = Array(params[:widgets]).map(&:to_s) & OpenProject::Planniq::FinanceDashboard::WIDGETS
      keys.empty? ? OpenProject::Planniq::FinanceDashboard::WIDGETS : keys
    end
  end
end
