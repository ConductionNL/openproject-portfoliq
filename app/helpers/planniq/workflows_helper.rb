# frozen_string_literal: true

module Planniq
  # Words for the workflow canvas (change workflows): a trigger, a step and the palette.
  module WorkflowsHelper
    CONDITIONS = %w[label way_of_working type project status priority field].freeze
    PALETTE = { "trigger" => %w[status_reached date_reached project_created budget_limit period_ends],
                "condition" => %w[label way_of_working type field],
                "approval" => %w[approval approval:group],
                "action" => %w[set_field create_work_item notify post_news nextcloud_folder post_element wait] }.freeze
    # The icons of the canvas, as on the board.
    ICONS = { "trigger" => "M13 2 3 14h9l-1 8 10-12h-9z", "condition" => "M22 3H2l8 9.46V19l4 2v-8.54z",
              "approval" => "M9 11l3 3 8-8M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11",
              "set_field" => "M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z", "set_status" => "M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z",
              "create_work_item" => "M12 5v14M5 12h14", "notify" => "M18 8a6 6 0 0 0-12 0c0 7-3 9-3 9h18s-3-2-3-9M13.7 21a2 2 0 0 1-3.4 0",
              "post_element" => "M18 8a6 6 0 0 0-12 0c0 7-3 9-3 9h18s-3-2-3-9M13.7 21a2 2 0 0 1-3.4 0",
              "post_news" => "M3 11v2a1 1 0 0 0 1 1h3l5 4V6L7 10H4a1 1 0 0 0-1 1z", "nextcloud_folder" => "M3 7h6l2 2h10v10H3z",
              "wait" => "M12 7v5l3 2M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0z" }.freeze

    def planniq_workflow_icon(key)
      path = tag.path(d: ICONS[key] || ICONS["trigger"])
      tag.span(class: "planniq-canvas__icon") do
        tag.svg(path, width: 15, height: 15, viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": 2,
                      "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": true)
      end
    end

    def planniq_workflow_trigger(trigger)
      trigger ||= {}
      event = trigger["event"].presence || "created"
      trigger["title"].presence || t("planniq.workflows.trigger_text.#{event}", type: trigger["type"].presence || t("planniq.workflows.trigger.any_type"),
                                                                               status: trigger["status"].to_s, default: event)
    end

    def planniq_workflow_step(step)
      return step["title"] if step["title"].present?

      case step["kind"]
      when "condition"
        t("planniq.workflows.condition_text", field: t("planniq.workflows.fields.#{step['field']}", default: step["field"].to_s), value: step["value"].to_s)
      when "approval"
        t("planniq.workflows.approval_text", names: Array(step["approvers"]).join(", ").presence || "admin")
      else
        label = t("planniq.workflows.actions.#{step['action']}", default: step["action"].to_s)
        [label, step["type"], step["value"]].compact_blank.join(": ")
      end
    end

    # The step under a chosen path ("trigger", "1", "1.approved.0"), or the trigger as a step of its own.
    def planniq_workflow_chosen(workflow, chosen)
      return { "kind" => "trigger" }.merge(workflow.trigger) if chosen == "trigger"

      OpenProject::Planniq::Flow.at(workflow.steps, chosen.split(".").map { |p| p.match?(/\A\d+\z/) ? p.to_i : p })
    end

    # [[group, [[value, label], ...]], ...] for the palette; the + menus leave the triggers out.
    def planniq_workflow_palette(triggers: true)
      groups = PALETTE.map do |group, keys|
        items = keys.map do |key|
          case group
          when "trigger" then ["trigger:#{key}", t("planniq.workflows.palette_items.triggers.#{key}")]
          when "condition" then ["condition:#{key}", t("planniq.workflows.palette_items.conditions.#{key}")]
          when "approval" then [key, t("planniq.workflows.palette_items.#{key.tr(':', '_')}")]
          else ["action:#{key}", t("planniq.workflows.actions.#{key}")]
          end
        end
        [group, items]
      end
      triggers ? groups : groups.reject { |group, _| group == "trigger" }
    end
  end
end
