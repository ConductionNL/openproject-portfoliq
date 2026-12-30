# frozen_string_literal: true

module OpenProject
  module Planniq
    # The OpenProject releases this plugin is tested on. The same release as openproject-thematiq, so both plugins
    # run in one image. Raise it in both plugins together.
    module Compatible
      TESTED = ["17.9.1"].freeze

      # True when the running OpenProject is a tested release. nil outside OpenProject.
      def self.tested?(version = running)
        version && TESTED.include?(version)
      end

      # The running OpenProject release, or nil when there is none (plain Ruby, the unit tests).
      def self.running
        defined?(::OpenProject::VERSION) ? ::OpenProject::VERSION.to_semver : nil
      rescue StandardError
        nil
      end
    end
  end
end
