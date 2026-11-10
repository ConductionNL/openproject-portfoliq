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
      @tab = %w[teams mine].include?(params[:tab].to_s) ? params[:tab].to_s : "all"
      @filter = @tab == "all" && OpenProject::Planniq::People::FILTERS.include?(params[:filter].to_s) ? params[:filter].to_s : "all"
      @planniq_all = User.current.admin? && params[:all].present?
      @people = OpenProject::Planniq::PeoplePage.load(User.current, query: @query, filter: @filter, all: @planniq_all, person: params[:person])
      render layout: "base"
    end
  end
end
