# frozen_string_literal: true

require "open_project/plugins"

module OpenProject
  module Planniq
    class Engine < ::Rails::Engine
      engine_name :openproject_planniq

      include OpenProject::Plugins::ActsAsOpEngine

      # Menus, permissions and project modules are added here as their OpenSpec changes are built.
      register "openproject-planniq",
               author_url: "https://github.com/ConductionNL/openproject-planniq",
               bundled: false,
               settings: { default: {} }

      config.after_initialize do
        next if OpenProject::Planniq::Compatible.tested?

        Rails.logger.warn(
          "[openproject-planniq] OpenProject #{OpenProject::Planniq::Compatible.running} is not a tested release. " \
          "Tested: #{OpenProject::Planniq::Compatible::TESTED.join(', ')}."
        )
      end
    end
  end
end
