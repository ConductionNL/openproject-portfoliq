# frozen_string_literal: true

module OpenProject
  module Planniq
    # Create work item as a dialog over every page: the dialog sits at the bottom of the page, hidden until Work item
    # under the green + opens it (9 November 2026, ADR 0039).
    class NewWorkItemHooks < OpenProject::Hook::ViewListener
      render_on :view_layouts_base_body_bottom, partial: "planniq/new_work_items/dialog"
      # In the head, so it hears the click before OpenProject's own create dialog does.
      render_on :view_layouts_base_html_head, partial: "planniq/new_work_items/head"
      # New project the same way (9 November 2026): the chooser as a dialog over every page, moved by its title bar.
      render_on :view_layouts_base_body_bottom, partial: "planniq/new_projects/global"
      render_on :view_layouts_base_html_head, partial: "planniq/new_projects/head"
      # The work item pane (9 November 2026): one click on a work item opens it on the right, a double click its page.
      render_on :view_layouts_base_body_bottom, partial: "planniq/work_item_pane/pane"
      # A project's icon for its way of working wherever its letters stood before its name (10 November 2026).
      render_on :view_layouts_base_body_bottom, partial: "planniq/project_icons/icons"
    end
  end
end
