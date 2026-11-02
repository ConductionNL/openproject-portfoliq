# frozen_string_literal: true

module Planniq
  # The cells of boards, backlogs, sprints and the team page (change boards-backlogs-teams): pills, counts against a
  # limit and links that keep the page's choices. Only markup and class names; the look is thematiq's (ADR 0015,
  # stylesheets/components/40-agile.css).
  module AgileHelper
    def planniq_status_pill(name)
      return "–" if name.blank?

      tag.span(name, class: "planniq-status planniq-status--#{name.to_s.parameterize}")
    end

    def planniq_type_label(name)
      tag.span(name, class: "planniq-type planniq-type--#{name.to_s.parameterize}")
    end

    # "3 of 4" against a limit, amber at it and red over it; a plain count without a limit.
    def planniq_wip_count(count, limit)
      state = OpenProject::Planniq::Agile.wip_state(count, limit)
      text = state == :none ? count.to_s : t("planniq.agile.of", count:, limit:)
      tag.span(text, class: ["planniq-wip", "planniq-wip--#{state}"], title: (t("planniq.agile.wip_#{state}") unless state == :none))
    end

    def planniq_points(points)
      points.nil? ? "–" : t("planniq.agile.points", count: points.to_i)
    end

    # The same page with some of its choices changed: tab, lanes, filter.
    def planniq_agile_url(**changes)
      query = request.query_parameters.merge(changes.transform_keys(&:to_s)).compact_blank
      "#{request.path}#{"?#{query.to_query}" if query.any?}"
    end

    def planniq_person(user)
      return tag.span("–", class: "planniq-list__meta") if user.nil?

      tag.span(class: "planniq-lead") do
        safe_join([avatar(user, size: "mini", hide_name: true, hover_card: { active: false }), tag.span(user.name, class: "planniq-lead__name")])
      end
    end

    def planniq_date_range(from, to)
      return t("planniq.overview.no_dates") unless from && to

      "#{format_date(from)} – #{format_date(to)}"
    end
  end
end
