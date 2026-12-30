# frozen_string_literal: true

module OpenProject
  module Planniq
    # OpenProject's frontend gets its date format from the configuration API, which turns %b into MMM and so on but
    # leaves %-d alone: the page then printed "%-4 Nov 2026". The twin writes 4 Nov 2026, so the directives without a
    # leading zero are turned over here.
    module MomentDates
      DIRECTIVES = { "%-d" => "D", "%-m" => "M", "%-H" => "H", "%-I" => "h" }.freeze

      def self.turn(format) = format&.gsub(/%-[dmHI]/, DIRECTIVES)

      def date_format = MomentDates.turn(super)

      def time_format = MomentDates.turn(super)
    end
  end
end
