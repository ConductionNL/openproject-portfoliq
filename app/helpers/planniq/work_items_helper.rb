# frozen_string_literal: true

module Planniq
  # The cells of the global Work items list (change work-items): type as a small label, status as a pill, the
  # assignee with OpenProject's avatar (thematiq's portrait). Only markup and class names; the look is thematiq's.
  module WorkItemsHelper
    def planniq_slug(text)
      text.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
    end

    def planniq_work_item_columns
      [{ key: :subject, label: t("planniq.work_items.columns.subject") }, { key: :type, label: t("planniq.work_items.columns.type") },
       { key: :status, label: t("planniq.work_items.columns.status") }, { key: :assignee, label: t("planniq.work_items.columns.assignee") },
       { key: :priority, label: t("planniq.work_items.columns.priority") }, { key: :due, label: t("planniq.work_items.columns.due") }]
    end

    def planniq_assignee_cell(row, users)
      user = users[row[:assignee_id]]
      return "–" if user.nil?

      tag.span(class: "planniq-lead") do
        safe_join([avatar(user, size: "default", hide_name: true, hover_card: { active: false }),
                   tag.span(user.name, class: "planniq-lead__name")])
      end
    end

    # The rows for thematiq's ListTable. A row's name opens it beside OpenProject's list (its split view).
    def planniq_work_item_rows(rows, users)
      rows.map do |row|
        { id: row[:id], href: "#{work_packages_path}/details/#{row[:id]}/overview", level: row[:level], group: row[:group],
          name: row[:subject],
          cells: { type: tag.span(row[:type], class: "planniq-type", style: planniq_colour_style("type", planniq_type_colours[row[:type]])),
                   status: tag.span(row[:status], class: "planniq-status planniq-status--#{planniq_slug(row[:status])}",
                                                  style: planniq_colour_style("status", planniq_status_colours[row[:status]])),
                   assignee: planniq_assignee_cell(row, users), priority: row[:priority].to_s.downcase, due: row[:due_text] },
          sort: { type: row[:type].to_s, status: row[:status].to_s, assignee: row[:assignee_name].to_s,
                  priority: row[:priority].to_s, due: row[:due_sort] || "9999" },
          filters: row[:facets] }
      end
    end

    # The colours OpenProject keeps for each type and status, by name, as OpAllWorkItems shows them.
    def planniq_type_colours
      @planniq_type_colours ||= ::Type.includes(:color).to_h { |type| [type.name, type.color&.hexcode] }
    end

    def planniq_status_colours
      @planniq_status_colours ||= ::Status.includes(:color).to_h { |status| [status.name, status.color&.hexcode] }
    end

    def planniq_colour_style(kind, hex)
      "--planniq-#{kind}-colour: #{hex}" if hex.to_s.match?(/\A#\h{3,8}\z/)
    end

    def planniq_work_item_groups(groups)
      groups.transform_values do |group|
        { id: group[:id], kind: group[:kind], owner: group[:owner], href: group[:identifier] && project_path(group[:identifier]) }
      end
    end
  end
end
