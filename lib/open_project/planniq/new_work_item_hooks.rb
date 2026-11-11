# frozen_string_literal: true

module OpenProject
  module Planniq
    # Create work item as a dialog over every page: the dialog sits at the bottom of the page, hidden until Work item
    # under the green + opens it (9 November 2026, ADR 0039).
    class NewWorkItemHooks < OpenProject::Hook::ViewListener
      # OpenProject's render_on defines one method per hook, so a second render_on for the same hook replaces the
      # first (found 11 November 2026: only the project icons still showed). Each hook renders all its partials here.
      BODY_BOTTOM = [
        "planniq/new_work_items/dialog",  # Create work item as a dialog over every page
        "planniq/new_projects/global",    # New project the same way, moved by its title bar
        "planniq/work_item_pane/pane",    # one click on a work item opens it on the right, a double click its page
        "planniq/project_icons/icons"     # a project's icon for its way of working before its name
      ].freeze
      # In the head, so they hear the click before OpenProject's own create dialogs do.
      HTML_HEAD = ["planniq/new_work_items/head", "planniq/new_projects/head"].freeze

      def view_layouts_base_body_bottom(context) = render_all(context, BODY_BOTTOM)
      def view_layouts_base_html_head(context) = render_all(context, HTML_HEAD)

      private

      def render_all(context, partials)
        caller = context[:hook_caller]
        return "" unless caller.respond_to?(:render)

        partials.map { |partial| caller.send(:render, partial:, locals: context) }.join.html_safe
      end
    end
  end
end
