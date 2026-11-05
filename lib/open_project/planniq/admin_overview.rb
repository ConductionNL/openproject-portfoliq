# frozen_string_literal: true

module OpenProject
  module Planniq
    # Administration's overview as OpAdmin draws it: a card per area with what is set up there, each line a link to its
    # page. ?classic=1 keeps OpenProject's tiles, and its side menu stays. Needs Rails.
    module AdminOverview
      class << self
        def install!
          controller = ::AdminController
          return if controller.include?(Callbacks)

          controller.include(Callbacks)
        end

        # [{ key:, lines: [[label key, value, href, on]] }], only what this instance has.
        def cards
          [card("users", users), card("work", work), card("auth", auth), card("storages", storages), card("forges", forges),
           card("design", design), card("plugins", plugins)]
        end

        def counts = { projects: ::Project.active.count, users: ::User.active.not_builtin.count }

        # What administrators changed last on projects: [{ at:, who:, project: }].
        def recent(limit = 5)
          admins = ::User.where(admin: true).select(:id)
          journals = ::Journal.where(journable_type: "Project", user_id: admins, journable_id: ::Project.active.select(:id)).order(created_at: :desc).limit(limit).includes(:user).to_a
          names = ::Project.active.where(id: journals.map(&:journable_id)).pluck(:id, :name).to_h
          journals.filter_map { |j| names[j.journable_id] && { at: j.created_at, who: j.user&.name, project: names[j.journable_id], id: j.journable_id } }
        end

        # Two-factor as OpenProject has it set: enforced, offered or off; nil when the module is not there.
        def two_factor
          manager = "OpenProject::TwoFactorAuthentication::TokenStrategyManager".safe_constantize
          return nil unless manager
          return "enforced" if manager.enforced?

          manager.enabled? ? "offered" : "off"
        rescue StandardError
          nil
        end

        private

        def card(key, lines) = { key:, lines: }

        def users
          invited = ::User.invited.count
          [["users", I18n.t("planniq.admin.overview.users_value", active: ::User.active.not_builtin.count, invited:), "/users", false],
           ["groups", ::Group.count.to_s, "/groups", false],
           ["roles", ::Role.givable.count.to_s, "/admin/role_overview", false]]
        end

        def work
          [["types", ::Type.count.to_s, "/admin/type_overview", false], ["statuses", ::Status.count.to_s, "/statuses", false],
           ["workflows", I18n.t("planniq.admin.overview.per_type"), "/workflows", false]]
        end

        def auth
          names = defined?(::OpenIDConnect::Provider) ? ::OpenIDConnect::Provider.where(available: true).map(&:display_name) : []
          [["sign_in", names.presence&.to_sentence || I18n.t("planniq.admin.overview.passwords"), "/admin/settings/authentication", names.any?],
           ["sessions", Setting.session_ttl_enabled? ? I18n.t("planniq.admin.overview.minutes", minutes: Setting.session_ttl) : I18n.t("planniq.admin.overview.no_limit"), "/admin/settings/authentication", false]]
        end

        def storages
          list = defined?(::Storages::Storage) ? ::Storages::Storage.all.to_a : []
          [["nextcloud", list.first&.host.presence || I18n.t("planniq.admin.overview.not_connected"), "/admin/settings/storages", list.any?],
           ["project_folders", (defined?(::Storages::ProjectStorage) ? ::Storages::ProjectStorage.count : 0).to_s, "/admin/settings/storages", false]]
        end

        def forges
          settings = Attributes.read
          url = settings["forgejo_web"].presence || settings["forgejo_url"].presence
          [["forgejo", url ? url.sub(%r{\Ahttps?://}, "") : I18n.t("planniq.admin.overview.not_connected"), "/delivery", url.present?],
           ["repositories", (settings["forgejo_repos"] || {}).length.to_s, "/delivery", false]]
        end

        def design
          name = defined?(OpenProject::Thematiq) ? OpenProject::Thematiq.active_token_set&.name : nil
          [["design_system", name || I18n.t("planniq.admin.overview.default_look"), "/admin/thematiq", name.present?]]
        end

        def plugins
          names = ::Redmine::Plugin.all.map(&:id).map(&:to_s)
          { "planniq" => "openproject_planniq", "thematiq" => "openproject_thematiq", "backlogs" => "openproject_backlogs" }.map do |label, id|
            on = names.any? { |n| n == id || n == label }
            [label, I18n.t(on ? "planniq.admin.overview.on" : "planniq.admin.overview.off"), "/admin/plugins", on]
          end
        end
      end

      module Callbacks
        def self.included(base)
          base.before_action :planniq_overview, only: :index
        end

        private

        def planniq_overview
          return if params[:classic].present? || !User.current.admin? || !request.format.html?

          @planniq_cards = AdminOverview.cards
          @planniq_counts = AdminOverview.counts
          render "planniq/admin/overview"
        end
      end
    end
  end
end
