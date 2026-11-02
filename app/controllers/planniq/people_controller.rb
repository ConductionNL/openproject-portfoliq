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
      @filter = OpenProject::Planniq::People::FILTERS.include?(params[:filter].to_s) ? params[:filter].to_s : "all"
      @people = OpenProject::Planniq::PeoplePage.load(User.current, query: @query, filter: @filter)
      render layout: "base"
    end
  end
end
