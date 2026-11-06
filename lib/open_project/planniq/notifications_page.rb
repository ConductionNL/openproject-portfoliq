# frozen_string_literal: true

module OpenProject
  module Planniq
    # Notifications as OpNotifications draws them: one list by day with who did what, the text, the work item and an
    # action, in place of core's list; the side menu by where it came from. Nextcloud is drawn but stays empty until it
    # is linked. Needs Rails.
    module NotificationsPage
      # The menu's groups and core's reasons in them.
      GROUPS = { "mentioned" => %w[mentioned], "assigned" => %w[assigned responsible],
                 "watched" => %w[watched commented subscribed created processed prioritized scheduled shared],
                 "dates" => %w[date_alert_start_date date_alert_due_date reminder] }.freeze
      NEXTCLOUD = %w[files calendar talk].freeze
      GROUP_BY = %w[day project reason].freeze

      class << self
        def install!
          return unless defined?(::NotificationsController) && defined?(::Notifications::Menu)

          unless ::NotificationsController.include?(Callbacks)
            ::NotificationsController.include(Callbacks)
            ::NotificationsController.helper(::Planniq::AgileHelper)
            ::NotificationsController.before_action(:planniq_notifications, only: :index)
          end
          ::Notifications::Menu.prepend(MenuItems) unless ::Notifications::Menu.include?(MenuItems)
        end

        def unread(user) = ::Notification.where(recipient: user, read_ian: false)

        # Unread per group of the menu.
        def counts(user)
          by_reason = unread(user).group(:reason).count
          GROUPS.transform_values { |reasons| reasons.sum { |reason| by_reason[reason].to_i } }
        end

        # { sections: [{ title:, rows: }], total:, unread:, group_by:, source:, counts: }.
        def load(user, group: nil, source: nil, group_by: nil)
          group_by = GROUP_BY.include?(group_by) ? group_by : "day"
          nextcloud = source == "nextcloud" || NEXTCLOUD.include?(group)
          scope = ::Notification.where(recipient: user).where.not(read_ian: nil).includes(:actor, :journal, :resource)
          scope = scope.where(reason: GROUPS[group]) if GROUPS.key?(group)
          rows = nextcloud ? [] : scope.order(created_at: :desc).limit(200).map { |n| row(n, user) }.compact
          all = ::Notification.where(recipient: user).where.not(read_ian: nil).count
          { sections: sections(rows, group_by, user), total: all, openproject: all, nextcloud: nextcloud, group_by:,
            source: nextcloud ? "nextcloud" : source, counts: counts(user), unread: unread(user).count }
        end

        private

        def row(notification, user)
          wp = notification.resource
          return unless wp.is_a?(::WorkPackage)

          actor = notification.actor
          { id: notification.id, unread: !notification.read_ian, wp:, actor:, initials: initials(actor),
            title: title(notification, wp), text: text(notification, wp), reason: kind(notification),
            at: notification.created_at.in_time_zone(user.time_zone), action: action(notification),
            where: where(notification, wp) }
        end

        def initials(actor) = actor ? actor.name.split.map { |word| word[0] }.join.upcase.first(2) : "DA"

        def kind(notification) = GROUPS.find { |_, reasons| reasons.include?(notification.reason) }&.first || "watched"

        def changed_status?(notification)
          notification.journal&.get_changes&.key?("status_id")
        rescue StandardError
          false
        end

        def title(notification, wp)
          name = notification.actor&.name
          case notification.reason
          when "mentioned" then I18n.t("planniq.notifications.titles.mentioned", name:)
          when "assigned" then I18n.t("planniq.notifications.titles.assigned", name:)
          when "responsible" then I18n.t("planniq.notifications.titles.responsible", name:)
          when "date_alert_start_date", "date_alert_due_date" then I18n.t("planniq.notifications.titles.due")
          when "reminder" then I18n.t("planniq.notifications.titles.reminder")
          when "shared" then I18n.t("planniq.notifications.titles.shared", name:)
          else
            return I18n.t("planniq.notifications.titles.status", name:, status: wp.status&.name.to_s.downcase) if changed_status?(notification)

            I18n.t("planniq.notifications.titles.#{notification.journal&.notes.present? ? 'commented' : 'updated'}", name:)
          end
        end

        def text(notification, wp)
          return I18n.t("planniq.notifications.due_on", subject: wp.subject, date: I18n.l(wp.due_date, format: "%A %-d %B")) if notification.date_alert? && wp.due_date

          note = notification.journal&.notes.to_s.gsub(/<[^>]+>/, " ").squish
          note.present? ? "“#{note.truncate(200)}”" : wp.subject
        end

        def action(notification)
          notification.reason == "mentioned" ? "reply" : "open"
        end

        def where(notification, wp)
          label = if notification.date_alert? then I18n.t("planniq.notifications.date_alert")
                  elsif changed_status?(notification) then I18n.t("planniq.notifications.status")
                  elsif notification.journal&.notes.present? then I18n.t("planniq.notifications.activity")
                  end
          [wp.project&.name, label].compact.join(" · ")
        end

        def sections(rows, group_by, user)
          case group_by
          when "project" then rows.group_by { |r| r[:wp].project&.name.to_s }.map { |title, list| { title:, rows: list } }
          when "reason" then rows.group_by { |r| r[:reason] }.map { |key, list| { title: I18n.t("planniq.notifications.menu.#{key}"), rows: list } }
          else rows.group_by { |r| r[:at].to_date }.map { |day, list| { title: day_title(day, user), rows: list } }
          end
        end

        def day_title(day, user)
          today = Time.current.in_time_zone(user.time_zone).to_date
          name = I18n.l(day, format: "%A %-d %B")
          day == today ? I18n.t("planniq.notifications.today", day: name) : name
        end
      end

      # The page in place of core's list, which is drawn by the frontend. It keeps core's layout, so the side menu stays.
      module Callbacks
        private

        def planniq_notifications
          return if turbo_frame_request? || !request.format.html?

          @notes = NotificationsPage.load(current_user, group: params[:group].presence, source: params[:source].presence,
                                                        group_by: params[:group_by].presence)
          render "planniq/notifications/index", layout: "notifications"
        end
      end

      # The side menu of OpNotifications.
      module MenuItems
        def menu_items
          counts = NotificationsPage.counts(current_user)
          words = ->(key) { I18n.t("planniq.notifications.menu.#{key}") }
          group = params[:group].to_s
          item = lambda do |key, icon, count: nil|
            menu_item(title: words.call(key), icon_key: icon, count: count&.positive? ? count : nil, selected: group == key,
                      href: notifications_center_path(group: key))
          end
          [OpenProject::Menu::MenuGroup.new(header: nil, children: [
                                              menu_item(title: words.call("all"), icon_key: :bell, count: counts.values.sum.positive? ? NotificationsPage.unread(current_user).count : nil,
                                                        selected: group.empty?, href: notifications_center_path),
                                              menu_item(title: words.call("activity"), icon_key: :pulse, selected: false, href: "/activity")
                                            ]),
           OpenProject::Menu::MenuGroup.new(header: I18n.t("planniq.notifications.from_openproject"), children: [
                                              item.call("mentioned", :mention, count: counts["mentioned"]), item.call("assigned", :person, count: counts["assigned"]),
                                              item.call("watched", :eye, count: counts["watched"]), item.call("dates", :calendar, count: counts["dates"])
                                            ]),
           OpenProject::Menu::MenuGroup.new(header: I18n.t("planniq.notifications.from_nextcloud"), children: [
                                              item.call("files", :"file-directory"), item.call("calendar", :calendar), item.call("talk", :comment)
                                            ]),
           OpenProject::Menu::MenuGroup.new(header: I18n.t("planniq.notifications.settings"), children: [
                                              menu_item(title: words.call("settings"), icon_key: :gear, selected: false, href: "/my/notifications")
                                            ])]
        end
      end
    end
  end
end
