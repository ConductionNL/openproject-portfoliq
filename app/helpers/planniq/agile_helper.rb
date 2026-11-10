# frozen_string_literal: true

module Planniq
  # The cells of boards, backlogs, sprints and the team page (change boards-backlogs-teams): pills, counts against a
  # limit and links that keep the page's choices. Only markup and class names; the look is thematiq's (ADR 0015,
  # stylesheets/components/40-agile.css).
  module AgileHelper
    include ColoursHelper

    # The funnel filter of a page, in the browser: the button with its facets, and the attributes of a row it filters.
    def planniq_filter_button(id, target, facets, off: {})
      return unless defined?(Thematiq::Components::FilterComponent)

      facets = facets.transform_values { |values| values.compact_blank.uniq.sort }.reject { |_, values| values.length < 2 }
      render(Thematiq::Components::FilterComponent.new(id:, target:, facets:, off:)) if facets.any?
    end

    def planniq_filter_attrs(values)
      return unless defined?(OpenProject::Thematiq::Components)

      tag.attributes({ "data-filter-row": "" }.merge(values.to_h { |name, value| [:"data-f-#{OpenProject::Thematiq::Components.key(name)}", value] }))
    end

    def planniq_status_pill(name)
      return "–" if name.blank?

      colour = planniq_status_colours[name.to_s]
      tag.span(name, class: ["planniq-status", "planniq-status--#{name.to_s.parameterize}", ("planniq-status--dot" if colour)],
                     style: planniq_colour_style("status", colour))
    end

    # An icon for a button on a page head, drawn as the boards draw it.
    PLANNIQ_ICONS = {
      plus: "M12 5v14M5 12h14", board: "M3 4h18v16H3zM9 4v16M15 4v16", filter: "M3 5h18l-7 8v6l-4 2v-8z",
      export: "M12 3v12M7 10l5 5 5-5M4 19h16", calendar: "M4 6h16v15H4zM4 10h16M8 3v4M16 3v4",
      chart: "M3 3v18h18M7 15l4-4 3 3 6-7", save: "M5 3h11l5 5v13H3V3zM8 3v5h7V3M7 21v-7h10v7",
      document: "M6 2h9l5 5v15H6zM14 2v6h6M9 13h8M9 17h8", rss: "M4 11a9 9 0 0 1 9 9M4 4a16 16 0 0 1 16 16M5 19h.01",
      people: "M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8M22 21v-2a4 4 0 0 0-3-3.9"
    }.freeze

    def planniq_icon(name)
      tag.svg(tag.path(d: PLANNIQ_ICONS.fetch(name)), width: 16, height: 16, viewBox: "0 0 24 24", fill: "none", stroke: "currentColor",
                                                      "stroke-width": 2, "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": "true")
    end

    # A button with its icon before the words.
    def planniq_icon_button(icon, words, url, **options)
      link_to(safe_join([planniq_icon(icon), words]), url, **options)
    end

    def planniq_type_label(name)
      tag.span(name, class: "planniq-type planniq-type--#{name.to_s.parameterize}",
                     style: planniq_colour_style("type", planniq_type_colours[name.to_s]))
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

    # The head of a page as the boards draw it: the project's place in the tree, the title with its kind and chips
    # beside it, the actions on the right and the description under it. The actions come from the block.
    #   planniq_page_head(@project.name, kind: :scrum_team, chips: ["Long-lived"], description: text) { buttons }
    # crumbs: false leaves out the trail; a page outside a project has none.
    # The star on a project's Overview (10 November 2026, ADR 0039): it adds the project to the person's favourites,
    # OpenProject's own (Favorite), which the star in the top bar lists; pressed, it takes it off again.
    def planniq_favourite_button(project)
      return unless User.current.logged? && project.respond_to?(:favorited_by?)

      on = project.favorited_by?(User.current)
      label = t(on ? "planniq.overview.favourite.remove" : "planniq.overview.favourite.add", name: project.name)
      star = tag.svg(tag.path(d: "m12 2 3.09 6.26L22 9.27l-5 4.87 1.18 6.88L12 17.77l-6.18 3.25L7 14.14 2 9.27l6.91-1.01z"), width: 20, height: 20, viewBox: "0 0 24 24", fill: on ? "currentColor" : "none",
                     stroke: "currentColor", "stroke-width": 1.75, "stroke-linejoin": "round", "aria-hidden": true)
      button_to("/projects/#{project.id}/favorite", method: on ? :delete : :post, class: "planniq-favourite#{' is-on' if on}",
                form_class: "planniq-favourite__form", title: label, "aria-label": label, "aria-pressed": on.to_s,
                data: { turbo: false, test_selector: "planniq-favourite" }) { star }
    end

    def planniq_page_head(title, kind: nil, chips: [], description: nil, crumbs: true, trail: nil, number: nil, test_selector: nil, &actions)
      render(partial: "planniq/shared/page_head",
             locals: { title:, kind:, chips: Array(chips).compact_blank, description:, test_selector:, number:,
                       # No breadcrumbs on a project's pages (9 November 2026, ADR 0039): its menu says where you are.
                       trail: @project&.persisted? ? [] : (trail || []),
                       actions: actions ? capture(&actions) : nil })
    end

    # The visible ancestors of a project, then the project itself when the page is one of its modules.
    def planniq_trail(project, title)
      steps = project.ancestors.select(&:visible?).map { |a| { name: a.name, href: project_path(a) } }
      steps << { name: project.name, href: project_path(project) } unless title == project.name
      steps
    end

    # A sprint's dates as the boards write them: 12 to 23 October, or 26 October to 6 November.
    def planniq_sprint_range(from, to, month: "%B")
      return t("planniq.overview.no_dates") unless from && to

      first = from.month == to.month ? from.day.to_s : l(from, format: "%-d #{month}")
      t("planniq.agile.range", from: first, to: l(to, format: "%-d #{month}"))
    end

    def planniq_date_range(from, to)
      return t("planniq.overview.no_dates") unless from && to

      "#{format_date(from)} – #{format_date(to)}"
    end
  end
end
