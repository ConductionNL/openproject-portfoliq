# frozen_string_literal: true

module Planniq
  # A scheduled report of Finances to its owner: its figures and a link to the whole report.
  class ReportMailer < ::ApplicationMailer
    def report(user, key, result)
      with_locale_for(user) do
        @name = I18n.t("planniq.money.reports.names.#{key}")
        @figures = result[:figures].map { |name, value, _| [I18n.t("planniq.money.reports.columns.#{name}", default: name.to_s), value] }
        @rows = result[:rows].length
        @url = "#{Setting.protocol}://#{Setting.host_name}#{OpenProject::Configuration.rails_relative_url_root}/finances?tab=reports&report=#{key}"
        mail(to: user, subject: I18n.t("planniq.money.reports.mail_subject", name: @name))
      end
    end
  end
end
