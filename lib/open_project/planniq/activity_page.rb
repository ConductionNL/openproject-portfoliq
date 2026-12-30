# frozen_string_literal: true

module OpenProject
  module Planniq
    # A project's Activity as OpProjectActivity draws it: pills that choose what shows, and per day a card with a row per
    # event. The events are OpenProject's own, from its fetcher. ?classic=1 keeps OpenProject's page.
    module ActivityPage
      TYPES = { "work_packages" => "work_item", "wiki_edits" => "wiki", "time_entries" => "time", "news" => "news",
                "meetings" => "meeting", "project_details" => "details", "project_attributes" => "details", "documents" => "document" }.freeze

      class << self
        def install!
          controller = ::ActivitiesController
          return if controller.include?(Callbacks)

          controller.include(Callbacks)
          controller.helper(::Planniq::ProjectsHelper)
          controller.helper(::Planniq::AgileHelper)
        end

        def kind(event_type) = TYPES.find { |key, _| event_type.to_s.start_with?(key.delete_suffix("s")) }&.last || "details"

        # The journal's changes as sentences, without markup, or nothing when an event has none.
        def changes(event)
          journal = event.respond_to?(:journal) ? event.journal : nil
          return [] unless journal.respond_to?(:details) && journal.respond_to?(:render_detail)

          journal.details.keys.filter_map { |key| journal.render_detail([key, journal.details[key]], html: false) rescue nil }.first(3) # rubocop:disable Style/RescueModifier
        end
      end

      module Callbacks
        def self.included(base)
          base.before_action :planniq_activity, only: :index
        end

        private

        def planniq_activity
          return if params[:classic].present? || @project.nil? || request.format.atom?

          @planniq_events = @activity.events(from: @date_from.to_datetime, to: @date_to.to_datetime, limit: 60)
          render "planniq/activity/show", layout: "base"
        end
      end
    end
  end
end
