# frozen_string_literal: true

module Planniq
  # The progress ring and the status of a goal (change goals). Only markup and class names; the look is thematiq's.
  module GoalsHelper
    def planniq_ring(percent, label)
      filled, rest = OpenProject::Planniq::Goals.ring(percent.to_i)
      tag.span(class: "planniq-ring", role: "img", "aria-label": label) do
        safe_join([
                    tag.svg(viewBox: "0 0 60 60", width: 60, height: 60, "aria-hidden": "true") do
                      safe_join([tag.circle(class: "planniq-ring__track", cx: 30, cy: 30, r: 26),
                                 tag.circle(class: "planniq-ring__fill", cx: 30, cy: 30, r: 26, "stroke-dasharray": "#{filled} #{rest}",
                                            transform: "rotate(-90 30 30)")])
                    end,
                    tag.span(percent.nil? ? "–" : "#{percent} %", class: "planniq-ring__text")
                  ])
      end
    end

    def planniq_goal_status(status)
      return tag.span(t("planniq.goals.no_check_in"), class: "planniq-list__meta") if status.blank?

      tag.span(t("planniq.goals.statuses.#{status}"), class: "planniq-status planniq-status--#{status.tr('_', '-')}")
    end
  end
end
