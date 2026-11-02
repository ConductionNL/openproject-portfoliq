# frozen_string_literal: true

module Planniq
  # Value streams as label views (change value-streams): the list of labels with their trains, and a value stream's
  # page with the tabs Overview, Work items, Boards, Backlogs and Roadmaps, each the portfolio's work filtered on the
  # label. Only what the person can see.
  class ValueStreamsController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :index, :show
    menu_item :planniq_portfolios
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
      render layout: "base"
    end
  end
end
