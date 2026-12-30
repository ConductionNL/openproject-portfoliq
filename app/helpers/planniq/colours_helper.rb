# frozen_string_literal: true

module Planniq
  # The colours OpenProject keeps for each type and status, by name, as the twin's lists and boards show them
  # (OpAllWorkItems, OpAllBoards). The cell gets them as a CSS variable; thematiq draws with it.
  module ColoursHelper
    def planniq_type_colours
      @planniq_type_colours ||= ::Type.includes(:color).to_h { |type| [type.name, type.color&.hexcode] }
    end

    def planniq_status_colours
      @planniq_status_colours ||= ::Status.includes(:color).to_h { |status| [status.name, status.color&.hexcode] }
    end

    def planniq_colour_style(kind, hex)
      "--planniq-#{kind}-colour: #{hex}" if hex.to_s.match?(/\A#\h{3,8}\z/)
    end
  end
end
