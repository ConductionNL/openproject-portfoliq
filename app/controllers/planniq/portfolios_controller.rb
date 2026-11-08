# frozen_string_literal: true

module Planniq
  # Planniq's Portfolios page (change portfolios): the portfolio backlog and the tabs Strategic goals, Portfolio
  # kanban, Release trains and Programs, over the projects the person can see. OpenProject's own portfolio list stays
  # at /portfolios (it needs the Enterprise token).
  class PortfoliosController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :index
    menu_item :planniq_portfolios
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper
    helper ::Planniq::PortfoliosHelper

    def index
      tab = OpenProject::Planniq::PortfoliosPage::TABS.include?(params[:tab].to_s) ? params[:tab].to_s : "all"
      @planniq_all = User.current.admin? && params[:all].present?
      group_by = params[:group_by].to_s == "value_stream" ? "value_stream" : "portfolio"
      @portfolios = OpenProject::Planniq::PortfoliosPage.load(user: User.current, tab:, view: params[:view].presence, all: @planniq_all,
                                                             group_by:, none: t("planniq.portfolios.no_stream"))
      @planniq_leads = ::User.where(id: @portfolios[:rows].filter_map { |row| row[:lead_id] }.uniq).index_by(&:id)
      render layout: "base"
    end
  end
end
