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

        # The global permissions that make someone part of administration without being an administrator.
        STEWARD = %i[manage_user create_user manage_placeholder_user manage_planniq_workflows].freeze

        def steward?(user) = user.admin? || STEWARD.any? { |permission| user.allowed_globally?(permission) }

        # [{ key:, lines: [[label key, value, href, on]] }], only what this instance has. Someone with only some of
        # administration's rights gets the cards and lines of those (OpAdmin as they see it).
        def cards(user = ::User.current)
          return [card("users", users), card("work", work), card("auth", auth), card("storages", storages), card("forges", forges),
                  card("design", design), card("plugins", plugins)] if user.admin?

          may = ->(*permissions) { permissions.any? { |p| user.allowed_globally?(p) } }
          people = []
          people << users.first if may.call(:manage_user, :create_user)
          people << ["placeholders", ::PlaceholderUser.count.to_s, "/placeholder_users", false] if may.call(:manage_placeholder_user)
          people << users.last if may.call(:manage_planniq_workflows)
          work_lines = may.call(:manage_planniq_workflows) ? [work.first, work.last] : []
          [card("users", people), card("work", work_lines)].reject { |c| c[:lines].empty? }
        end

        def counts = { projects: ::Project.active.count, users: ::User.active.not_builtin.count }

        # What administration changed last on projects, by administrators and by people with administration's rights:
        # [{ at:, who:, project:, id: }].
        def recent(limit = 5)
          stewards = ::User.where(admin: true).pluck(:id) +
                     ::Member.where(project_id: nil).joins(:roles).where(roles: { type: "GlobalRole" }).pluck(:user_id)
          journals = ::Journal.where(journable_type: "Project", user_id: stewards.uniq, journable_id: ::Project.active.select(:id))
                              .where.not(version: 1).order(created_at: :desc).limit(limit).includes(:user).to_a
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
          return if params[:classic].present? || !request.format.html? || !AdminOverview.steward?(User.current)

          @planniq_cards = AdminOverview.cards(User.current)
          return if @planniq_cards.empty?

          @planniq_counts = AdminOverview.counts
          render "planniq/admin/overview"
        end
      end
    end
  end
end
