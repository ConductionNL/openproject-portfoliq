# frozen_string_literal: true

module OpenProject
  module Planniq
    # The page's dragged sizes in the head, so that a widget has its size before the page shows.
    class WidgetSizeHooks < OpenProject::Hook::ViewListener
      def view_layouts_base_html_head(context = {})
        request = context[:request]
        return "" unless User.current.logged? && request&.get?

        page = WidgetSizes.page(request.path, request.params[:tab])
        tag.meta(name: "widget-sizes", content: ::Planniq::WidgetSize.of(User.current, page).to_json,
                 data: { page:, url: "#{OpenProject::Configuration.rails_relative_url_root}/widget_sizes" })
      end
    end
  end
end
