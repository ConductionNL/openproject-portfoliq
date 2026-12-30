# frozen_string_literal: true

module OpenProject
  module Planniq
    # The page's dragged sizes in the head, so that a widget has its size before the page shows.
    class WidgetSizeHooks < OpenProject::Hook::ViewListener
      def view_layouts_base_html_head(context = {})
        request = context[:request]
        return "" unless User.current.logged? && request&.get?

        page = WidgetSizes.page(request.path, request.params[:tab])
        root = OpenProject::Configuration.rails_relative_url_root
        sizes = tag.meta(name: "widget-sizes", content: ::Planniq::WidgetSize.of(User.current, page).to_json,
                         data: { page:, url: "#{root}/widget_sizes" })
        project = context[:project]
        return sizes unless project

        # Where the Gantt chart asks for the critical path. Without this tag it offers none.
        safe_join([sizes, tag.meta(name: "critical-path", content: "#{root}/projects/#{project.identifier}/critical_path")])
      end
    end
  end
end
