# frozen_string_literal: true

module Planniq
  # What a person changes on their Home (change home): order and sizes from the widget grid, widgets added from Add
  # widget, Simple mode on and off, and back to the start of their role. Only their own layout.
  class HomeController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :layout, :add, :reset, :mood, :text

    def layout
      record = HomeLayout.for(User.current)
      record.layout = OpenProject::Planniq::Home.normalise(params.permit(layout: %i[key size]).to_h.fetch("layout", []))
      record.save!
      head :no_content
    end

    def add
      record = HomeLayout.for(User.current)
      current = record.layout.presence || OpenProject::Planniq::HomePage.layout_for(User.current)[:layout]
      keys = Array(params[:keys]).map(&:to_s)
      # mode=set (9 November 2026): a click on a card puts its widget on the page or takes it off; Close keeps exactly
      # the ticked widgets, in their place, and adds the new ones at the top.
      current = OpenProject::Planniq::Home.normalise(current).select { |w| keys.include?(w["key"]) } if params[:mode] == "set"
      record.layout = OpenProject::Planniq::Home.add(current, keys)
      record.simple = false
      record.save!
      redirect_to home_path
    end

    # How are we feeling today? One mood a day, which can change that day. Answers the widget's body for the page's
    # script, or goes back to Home.
    def mood
      pick = params[:mood].to_s
      if Mood::MOODS.include?(pick)
        record = Mood.find_or_initialize_by(user_id: User.current.id, day: Date.today)
        record.update!(mood: pick)
      end
      return redirect_to(home_path) unless request.xhr?

      render partial: "planniq/home/widgets/mood", locals: { d: OpenProject::Planniq::HomePage.data(User.current, ["mood"])["mood"] }
    end

    # The welcome widget's title and text are each person's own (9 November 2026); empty, or Use the administrator's
    # text, brings the administrator's welcome back.
    def text
      record = HomeLayout.for(User.current)
      if params[:reset].present?
        record.text_title = nil
        record.text_body = nil
      else
        record.text_title = params[:title].to_s.strip.presence&.first(200)
        record.text_body = params[:body].to_s.strip.presence&.first(20_000)
      end
      record.save!
      redirect_to home_path(anchor: "planniq-widget-welcome")
    end

    def reset
      HomeLayout.where(user_id: User.current.id).delete_all
      WidgetSize.where(user_id: User.current.id, page: home_path).delete_all
      redirect_to home_path
    end
  end
end
