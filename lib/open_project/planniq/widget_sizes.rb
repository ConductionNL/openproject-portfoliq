# frozen_string_literal: true

module OpenProject
  module Planniq
    # Every widget, card and tile can be dragged to a size by its corners (thematiq's widget_resize.js, ADR 0022). A
    # size is per person and per page, tab included, and lies over what the page draws: span is a number of columns of
    # a grid, width a percentage of a column that has no grid, height pixels. A size may have any of the three.
    module WidgetSizes
      PAGE_LENGTH = 255
      KEY_LENGTH = 120
      KEYS_PER_PAGE = 200
      LIMITS = { "span" => 1..24, "width" => 10..100, "height" => 40..2400 }.freeze

      class << self
        def page(path, tab = nil) = (tab.to_s.empty? ? path.to_s : "#{path}?tab=#{tab}")[0, PAGE_LENGTH]

        # Only whole numbers within the limits are kept.
        def clean(size)
          size.to_h.each_with_object({}) do |(name, value), out|
            range = LIMITS[name.to_s]
            number = Integer(value.to_s, exception: false)
            out[name.to_s] = number if range&.cover?(number)
          end
        end

        # The sizes of a page with this widget's size in them; an empty size puts the widget back as the page draws it.
        def merge(sizes, key, size)
          key = key.to_s[0, KEY_LENGTH]
          kept = clean(size)
          rest = sizes.to_h.except(key)
          return rest if kept.empty? || key.empty?
          return sizes.to_h if rest.length >= KEYS_PER_PAGE

          rest.merge(key => kept)
        end
      end
    end
  end
end
