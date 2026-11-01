# frozen_string_literal: true

module OpenProject
  module Planniq
    # What the plugin reports about itself, for `rake planniq:health` and for whoever runs it.
    # It reads nothing from the database, so it works while the database is away.
    module Health
      Report = Struct.new(:version, :openproject, :tested, :thematiq, keyword_init: true) do
        def lines
          [
            "openproject-planniq #{version}",
            "OpenProject #{openproject || 'not running'}#{tested ? '' : ', not a tested release'}",
            "openproject-thematiq #{thematiq || 'not installed'}"
          ]
        end
      end

      def self.report
        Report.new(
          version: VERSION,
          openproject: Compatible.running,
          tested: Compatible.tested? ? true : false,
          thematiq: thematiq_version
        )
      end

      # Planniq runs without thematiq. With it, the screens look as designed.
      def self.thematiq_version
        defined?(::OpenProject::Thematiq::VERSION) ? ::OpenProject::Thematiq::VERSION : nil
      end
    end
  end
end
