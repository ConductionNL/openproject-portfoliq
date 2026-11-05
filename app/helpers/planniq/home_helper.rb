# frozen_string_literal: true

module Planniq
  # The frame of a Home widget (change home): its title, a link to its page, and the handle, resize and remove
  # controls thematiq's widget grid works with (data-widget-*). Only markup; the look and the moving are thematiq's.
  module HomeHelper
    def planniq_widget(key, size, title:, link: nil, note: nil, movable: true, filter: {}, &)
      facets = filter.to_h { |name, value| [:"data-f-#{OpenProject::Thematiq::Components.key(name)}", value] } if filter.any? && defined?(OpenProject::Thematiq::Components)
      facets = facets ? facets.merge("data-filter-row": "") : {}
      tag.section(class: "planniq-widget", data: { widget_key: key, widget_size: size, test_selector: "planniq-widget-#{key}" },
                  "aria-labelledby": "planniq-widget-#{key}", **facets) do
        safe_join([
                    tag.header(class: "planniq-widget__head") do
                      safe_join([
                        (if movable
                           tag.button(type: "button", class: "planniq-widget__handle", data: { widget_handle: "" },
                                      "aria-label": t("planniq.home.move", title:))
                         end),
                        tag.h2(title, id: "planniq-widget-#{key}", class: "planniq-widget__title", data: { widget_title: "" }),
                        (link_to(link[0], link[1], class: "planniq-widget__link") if link),
                        (tag.span(note, class: "planniq-widget__note") if note && !link),
                        (if movable
                           safe_join([
                                       tag.button(type: "button", class: "planniq-widget__action planniq-widget__action--resize",
                                                  data: { widget_action: "resize" }, "aria-label": t("planniq.home.resize", title:)),
                                       tag.button(type: "button", class: "planniq-widget__action planniq-widget__action--remove",
                                                  data: { widget_action: "remove" }, "aria-label": t("planniq.home.remove", title:))
                                     ])
                         end)
                      ].compact)
                    end,
                    tag.div(class: "planniq-widget__body", &)
                  ])
      end
    end

    # The link in a widget's head, as OpHome draws it ("All 5" over the list it opens), or nil.
    def planniq_home_link(key, data)
      case key
      when "assigned" then [t("planniq.home.all_count", count: data[:total]), work_packages_path(view: "mine")] if data[:total]
      when "projects" then [t("planniq.home.all_count", count: data[:total]), projects_path] if data[:total]
      when "due_week", "today_tomorrow" then [t("planniq.agile.calendar"), meetings_path(tab: "calendar")]
      when "news" then [t("planniq.home.all"), news_index_path]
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
