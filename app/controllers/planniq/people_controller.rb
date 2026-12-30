# frozen_string_literal: true

module Planniq
  # People (change people-and-account): everyone in your projects, searchable and filtered; rates for who may see them.
  class PeopleController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :index
    menu_item :planniq_people
    helper ::Planniq::AgileHelper

    def index
      @query = params[:q].to_s.strip
      # Tabs All, Teams and My team (10 November 2026, ADR 0039); Teams and My team show everyone, by home team.
      # My role (10 November 2026): what was My page, your own panel and figures.
      @tab = %w[teams mine role].include?(params[:tab].to_s) ? params[:tab].to_s : "all"
      @filter = @tab == "all" && OpenProject::Planniq::People::FILTERS.include?(params[:filter].to_s) ? params[:filter].to_s : "all"
      @planniq_all = User.current.admin? && params[:all].present?
      @people = OpenProject::Planniq::PeoplePage.load(User.current, query: @query, filter: @filter, all: @planniq_all, person: @tab == "role" ? User.current.id : params[:person])
      @planniq_profile = OpenProject::Planniq::HomePage.profile(User.current) if @tab == "role"
      render layout: "base"
    end
  end
end
