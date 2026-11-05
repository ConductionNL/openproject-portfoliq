# frozen_string_literal: true

module OpenProject
  module Planniq
    # Account settings as OpAccount draws them: one page with its sections beside a small menu. The profile saves through
    # OpenProject's own form action; notifications, appearance and security lead to OpenProject's pages, which hold them.
    # ?classic=1 keeps OpenProject's page.
    module AccountPage
      FIELDS = ["Job title", "Location", "Working time", "Skills"].freeze

      class << self
        def install!
          controller = ::MyController
          return if controller.include?(Callbacks)

          controller.include(Callbacks)
          controller.helper(::Planniq::ProjectsHelper)
          controller.helper(::Planniq::AgileHelper)
        end

        def fields(user)
          known = ::UserCustomField.where(name: FIELDS).index_by(&:name)
          FIELDS.filter_map do |name|
            field = known[name] || next
            { name:, id: field.id, value: ::CustomValue.find_by(customized_type: "Principal", customized_id: user.id, custom_field_id: field.id)&.value }
          end
        end

        def notifications(user)
          setting = user.notification_settings.find_by(project_id: nil) || ::NotificationSetting.new(user:)

          [[:mentioned, setting.mentioned], [:assigned, setting.assignee], [:dates, setting.due_date.present?], [:news, setting.news_added], [:all, setting.work_package_commented]]
        end
      end

      module Callbacks
        def self.included(base)
          base.before_action :planniq_account, only: :account
        end

        private

        def planniq_account
          return if params[:classic].present?

          @planniq_fields = AccountPage.fields(@user)
          @planniq_alerts = AccountPage.notifications(@user)
          render "planniq/account/show", layout: "no_menu"
        end
      end
    end
  end
end
