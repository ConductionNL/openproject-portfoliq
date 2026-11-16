# frozen_string_literal: true

module Planniq
  # The cells of the global Work items list (change work-items): type as a small label, status as a pill, the
  # assignee with OpenProject's avatar (thematiq's portrait). Only markup and class names; the look is thematiq's.
  module WorkItemsHelper
    include ColoursHelper

    def planniq_slug(text)
      text.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
    end

    def planniq_work_item_columns
      [{ key: :subject, label: t("planniq.work_items.columns.subject") }, { key: :type, label: t("planniq.work_items.columns.type") },
       { key: :status, label: t("planniq.work_items.columns.status") }, { key: :assignee, label: t("planniq.work_items.columns.assignee") },
       { key: :priority, label: t("planniq.work_items.columns.priority") }, { key: :start, label: t("planniq.work_items.columns.start") }, { key: :due, label: t("planniq.work_items.columns.due") }]
    end

    def planniq_assignee_cell(row, users)
      user = users[row[:assignee_id]]
      return "–" if user.nil?

      tag.span(class: "planniq-lead") do
        safe_join([avatar(user, size: "default", hide_name: true, hover_card: { active: false }),
                   tag.span(user.name, class: "planniq-lead__name")])
      end
    end

    # A value of a row that a click changes in place: the field, the work item and, for a date, its ISO date.
    def planniq_wi_edit(row, field, content, date: nil)
      tag.span(content, class: "planniq-wi-val", data: { wi_edit: field, wi_id: row[:id], wi_date: date }, tabindex: 0, role: "button",
                        "aria-label": t("planniq.work_items.edit.change", field: t("planniq.work_items.columns.#{field}")))
    end

    # The rows for thematiq's ListTable. A row's name opens it beside OpenProject's list (its split view).
    def planniq_work_item_rows(rows, users)
      rows.map do |row|
        # Every work item shows its key (T-440, F-412): # is for projects and teams (ADR 0035).
        { id: row[:id], key: OpenProject::Planniq::ItemKeys.of(row[:id]), href: "#{planniq_work_items_base}/details/#{row[:id]}/overview", level: row[:level], group: row[:group],
          name: row[:subject], line: row[:from],
          # Each value can be changed in place (16 November 2026, design-system ADR 0039): work_items/_inline_edit.
          cells: { type: planniq_wi_edit(row, :type, tag.span(row[:type], class: "planniq-type", style: planniq_colour_style("type", planniq_type_colours[row[:type]]))),
                   status: planniq_wi_edit(row, :status, tag.span(row[:status], class: "planniq-status planniq-status--#{planniq_slug(row[:status])}",
                                                                              style: planniq_colour_style("status", planniq_status_colours[row[:status]]))),
                   assignee: planniq_wi_edit(row, :assignee, planniq_assignee_cell(row, users)), priority: planniq_wi_edit(row, :priority, row[:priority].to_s.downcase.presence || "–"),
                   start: planniq_wi_edit(row, :start, row[:start_text].presence || "–", date: row[:start_sort]),
                   due: planniq_wi_edit(row, :due, row[:due_text].presence || "–", date: row[:due_sort]) },
          sort: { type: row[:type].to_s, status: row[:status].to_s, assignee: row[:assignee_name].to_s,
                  priority: row[:priority].to_s, start: row[:start_sort] || "9999", due: row[:due_sort] || "9999" },
          filters: row[:facets] }
      end
    end

    # The saved views as pills in the Filter (8 November 2026): a view's pill opens it, the open one's pill lets go.
    # All open is no view of its own: it heads the statuses, with Closed.
    def planniq_work_item_views(current, state, counts, release, queries)
      OpenProject::Planniq::WorkItemRows::VIEWS.reject { |name| name == "open" }.map do |name|
        on = name == current
        { label: name == "release" ? (release || t("planniq.work_items.views.release")) : t("planniq.work_items.views.#{name}"),
          href: planniq_work_items_url(view: (name unless on), state:), count: counts[name], current: on }
      end + queries.map { |query| { label: query.name, href: work_packages_path(query_id: query.id) } }
    end

    # All open and Closed, at the head of the Filter's statuses: each switches its half on or off.
    def planniq_work_item_states(view, state)
      open = state != "closed"
      closed = state != "open"
      states = OpenProject::Planniq::WorkItemRows
      [{ label: t("planniq.work_items.views.open"), on: open, start: true,
         href: planniq_work_items_url(view:, state: states.state_of(open: !open, closed:, current: state)) },
       { label: t("planniq.work_items.states.closed"), on: closed, start: false,
         href: planniq_work_items_url(view:, state: states.state_of(open:, closed: !closed, current: state)) }]
    end

    def planniq_work_items_url(view:, state:)
      query = { view: (view unless view == "open"), state: (state unless state == "open") }.compact
      @planniq_within ? project_work_packages_path(@planniq_within, query) : work_packages_path(query)
    end

    # The list's own address: the global one, or a project's (9 November 2026).
    def planniq_work_items_base
      @planniq_within ? project_work_packages_path(@planniq_within) : work_packages_path
    end

    def planniq_work_item_groups(groups)
      # A group that is a project or a portfolio shows its icon (12 November 2026): a tile of its letters, which the
      # project icons turn into the icon of its kind and way of working.
      flat = %w[Type Status Assignee Priority]
      groups.to_h do |name, group|
        tile = !flat.include?(group[:kind]) && name != OpenProject::Planniq::WorkItemRows::UNCATEGORIZED &&
               tag.span(name.to_s.split.map { |w| w[0] }.join.first(2).upcase, class: "planniq-home__initials planniq-portfolio__tile", "aria-hidden": "true")
        [name, { id: group[:id], kind: group[:kind], owner: group[:owner], href: group[:identifier] && project_path(group[:identifier]), icon: tile || nil }]
      end
    end
  end
end
