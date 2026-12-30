# frozen_string_literal: true

module Planniq
  # The frame of a Home widget (change home): its title, a link to its page, and the handle, resize and remove
  # controls thematiq's widget grid works with (data-widget-*). Only markup; the look and the moving are thematiq's.
  module HomeHelper
    def planniq_widget(key, size, title:, own_title: nil, tail: nil, link: nil, note: nil, movable: true, removable: movable, filter: {}, &)
      facets = filter.to_h { |name, value| [:"data-f-#{OpenProject::Thematiq::Components.key(name)}", value] } if filter.any? && defined?(OpenProject::Thematiq::Components)
      facets = facets ? facets.merge("data-filter-row": "") : {}
      # A title of the person's own (12 November 2026, ADR 0039) replaces the widget's name; the pencil beside it renames.
      own_title = own_title.to_s.strip.presence
      tag.section(class: "planniq-widget", data: { widget_key: key, widget_size: size, widget_own_title: own_title, widget_tail: tail.to_i.positive? ? tail.to_i : nil, test_selector: "planniq-widget-#{key}" },
                  "aria-labelledby": "planniq-widget-#{key}", **facets) do
        safe_join([
                    tag.header(class: "planniq-widget__head") do
                      safe_join([
                        (if movable
                           tag.button(type: "button", class: "planniq-widget__handle", data: { widget_handle: "" },
                                      "aria-label": t("planniq.home.move", title:))
                         end),
                        tag.h2(id: "planniq-widget-#{key}", class: "planniq-widget__title", data: { widget_title: "" }) do
                          safe_join([
                            tag.span(own_title || title, class: "planniq-widget__name", data: { widget_name: "", widget_default: title }),
                            tag.button(type: "button", class: "planniq-widget__rename", data: { widget_action: "rename" },
                                       title: t("planniq.home.rename", title: own_title || title), "aria-label": t("planniq.home.rename", title: own_title || title)) do
                              tag.svg(tag.path(d: "M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z"), width: 14, height: 14, viewBox: "0 0 24 24", fill: "none",
                                      stroke: "currentColor", "stroke-width": 2, "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": "true")
                            end
                          ])
                        end,
                        (link_to(link[0], link[1], class: "planniq-widget__link") if link),
                        (tag.span(note, class: "planniq-widget__note") if note && !link),
                        # A widget takes its size from its corners (ADR 0022), so the head has no resize button.
                        (if removable
                           tag.button(type: "button", class: "planniq-widget__action planniq-widget__action--remove",
                                      data: { widget_action: "remove" }, "aria-label": t("planniq.home.remove", title:))
                         end)
                      ].compact)
                    end,
                    tag.div(class: "planniq-widget__body", &)
                  ])
      end
    end

    # A Delivery widget's head links to the Delivery page and its tab (16 November 2026): the project's on an Overview.
    def planniq_delivery_link(key, project = nil)
      tab = { "delivery_releases" => "releases", "delivery_prs" => "code", "delivery_pipelines" => "pipelines", "delivery_tests" => "tests" }[key.to_s]
      [t("planniq.delivery.title"), project ? planniq_project_delivery_path(project, part: tab) : planniq_delivery_path(tab:)]
    end

    # The link in a widget's head, as OpHome draws it ("All 5" over the list it opens), or nil.
    def planniq_home_link(key, data)
      return planniq_delivery_link(key) if key.to_s.start_with?("delivery_")

      case key
      when "assigned" then [t("planniq.home.all_count", count: data[:total]), work_packages_path(view: "mine")] if data[:total]
      when "projects" then [t("planniq.home.all_count", count: data[:total]), projects_path] if data[:total]
      when "due_week", "today_tomorrow" then [t("planniq.agile.calendar"), meetings_path(tab: "calendar")]
      when "news" then [t("planniq.home.all"), news_index_path]
      when "quick_tasks" then [data[:home].name, project_work_package_boards_path(data[:home])] if data[:home]
      when "time_week"
        project = data[:latest]&.first&.project
        [t("planniq.home.log_time"), planniq_money_path(project)] if project
      end
    end

    # When a news item was written, as OpHome says it: "Today, 07:40", or the day ("Fri 9 Oct").
    def planniq_news_when(time)
      return "" unless time

      local = time.in_time_zone
      local.to_date == Date.today ? t("planniq.home.today_at", time: local.strftime("%H:%M")) : l(local.to_date, format: "%a %-d %b")
    end

    def planniq_wp_line(wp)
      safe_join([planniq_type_label(wp.type&.name), " ", link_to(wp.subject, work_package_path(wp)),
                 tag.span(" #{wp.project&.name}", class: "planniq-list__meta")])
    end

    def planniq_hours(hours)
      t("planniq.home.hours", hours: format("%g", hours.to_f.round(1)))
    end
  end
end
