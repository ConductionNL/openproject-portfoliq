# frozen_string_literal: true

module Planniq
  # Words for the workflow canvas (change workflows): a trigger, a step and the palette.
  module WorkflowsHelper
    CONDITIONS = %w[type project status priority].freeze

    def planniq_workflow_trigger(trigger)
      trigger ||= {}
      event = trigger["event"].presence || "created"
      t("planniq.workflows.trigger_text.#{event}", type: trigger["type"].presence || t("planniq.workflows.trigger.any_type"),
                                                  status: trigger["status"].to_s, default: event)
    end

    def planniq_workflow_step(step)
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

    # [[group, [[value, label], ...]], ...] for the palette and the + menus.
    def planniq_workflow_palette
      [["condition", CONDITIONS.map { |f| ["condition:#{f}", t("planniq.workflows.palette_items.condition", field: t("planniq.workflows.fields.#{f}"))] }],
       ["approval", [["approval", t("planniq.workflows.palette_items.approval")]]],
       ["action", OpenProject::Planniq::Flow::ACTIONS.map { |a| ["action:#{a}", t("planniq.workflows.actions.#{a}")] }]]
    end
  end
end
