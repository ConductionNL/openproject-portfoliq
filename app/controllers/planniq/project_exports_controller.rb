# frozen_string_literal: true

require "csv"

module Planniq
  # The Projects list as CSV, with the columns planniq's list shows (change projects-list). Only the projects the
  # person can see, as on the page. OpenProject's own exports stay at /projects.csv.
  class ProjectExportsController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :show

    def show
      rows = OpenProject::Planniq::ProjectRows.build(OpenProject::Planniq::ProjectRows.load(user: User.current, archived: true, all: User.current.admin? && params[:all].present?))[:rows]
      send_data csv(rows), filename: "projects.csv", type: "text/csv; charset=utf-8"
    end

    private

    def csv(rows)
      CSV.generate do |out|
        out << [t("planniq.projects.columns.id"), t("planniq.projects.columns.portfolio")] +
               %i[name note label way lead role status progress finish].map { |key| t("planniq.projects.columns.#{key}") }
        rows.each do |row|
          out << [row[:id], row[:group], ("  " * row[:level]) + row[:name].to_s, row[:note], row[:label], row[:way], row[:lead_name],
                  row[:lead_role], row[:status], row[:progress_text], row[:finish_text]].map { |value| safe(value) }
        end
      end
    end

    # A cell a spreadsheet would read as a formula is written as text.
    def safe(value)
      text = value.to_s
      text.match?(/\A[=+\-@\t\r]/) ? "'#{text}" : text
    end
  end
end
