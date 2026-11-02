# frozen_string_literal: true

module Planniq
  # Value streams as label views (change value-streams): the list of labels with their trains, and a value stream's
  # views Overview, Work items, Boards, Backlogs and Roadmaps, each the portfolio's work filtered on the label. A value
  # stream is a label, not a project: its views open in its portfolio, so the portfolio's menu shows, with its items
  # leading to the label's views (ADR 0039). Only what the person can see.
  class ValueStreamsController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :index, :show
    menu_item :planniq_portfolios
    current_menu_item(:show) { |controller| controller.instance_variable_get(:@stream_menu_item) || :planniq_portfolios }
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper
    helper ::Planniq::PortfoliosHelper

    def index
      @streams = OpenProject::Planniq::ValueStreams.list(User.current)
      render layout: "base"
    end

    def show
      stream = OpenProject::Planniq::ValueStreams.find(User.current, params[:key])
      return render_404 unless stream

      tab = OpenProject::Planniq::ValueStreams::TABS.include?(params[:tab].to_s) ? params[:tab].to_s : "overview"
      @stream = OpenProject::Planniq::ValueStreams.load(User.current, stream, tab)
      in_portfolio(@stream[:portfolio], stream[:key], tab)
      render layout: "base"
    end

    private

    # The portfolio's menu with its items leading to the label's views; thematiq draws a menu item at the address a
    # page gives it (@thematiq_menu_links).
    def in_portfolio(portfolio, key, tab)
      return unless portfolio&.visible?(User.current)

      @project = portfolio
      @stream_menu_item = OpenProject::Planniq::ValueStreams.menu_item(tab)
      @thematiq_menu_links = OpenProject::Planniq::ValueStreams::MENU.to_h do |view, item|
        [item, planniq_value_stream_path(key, tab: (view == "overview" ? nil : view))]
      end
      @thematiq_menu_links["budgets"] = planniq_lean_budget_path(portfolio)
    end
  end
end
