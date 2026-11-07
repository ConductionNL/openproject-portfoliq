# frozen_string_literal: true

module Planniq
  # What a person changes on their Home (change home): order and sizes from the widget grid, widgets added from Add
  # widget, Simple mode on and off, and back to the start of their role. Only their own layout.
  class HomeController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :layout, :add, :simple, :reset

    def layout
      record = HomeLayout.for(User.current)
      record.layout = OpenProject::Planniq::Home.normalise(params.permit(layout: %i[key size]).to_h.fetch("layout", []))
      record.save!
      head :no_content
    end

    def add
      record = HomeLayout.for(User.current)
      current = record.layout.presence || OpenProject::Planniq::HomePage.layout_for(User.current)[:layout]
      record.layout = OpenProject::Planniq::Home.add(current, Array(params[:keys]))
      record.simple = false
      record.save!
      redirect_to home_path
    end

    def simple
      record = HomeLayout.for(User.current)
      record.layout = OpenProject::Planniq::HomePage.layout_for(User.current)[:layout] if record.layout.blank? && !record.simple
      record.simple = params[:on] == "1"
      record.save!
      redirect_to home_path
    end

    def reset
      HomeLayout.where(user_id: User.current.id).delete_all
      WidgetSize.where(user_id: User.current.id, page: home_path).delete_all
      redirect_to home_path
    end
  end
end
