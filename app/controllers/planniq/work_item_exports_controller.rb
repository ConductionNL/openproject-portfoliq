# frozen_string_literal: true

require "csv"

module Planniq
  # The global Work items list as CSV, with the columns planniq's list shows, for the chosen view (change work-items).
  # Only the work items the person can see. OpenProject's own exports stay with its list.
  class WorkItemExportsController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :show

    def show
      rows = OpenProject::Planniq::WorkItemRows
      within = params[:project].presence && ::Project.visible(User.current).find_by(identifier: params[:project])
      loaded = rows.load(user: User.current, within:)
      view = rows::VIEWS.include?(params[:view].to_s) ? params[:view].to_s : "open"
      built = rows.build(rows.view(loaded[:entries], view, user_id: User.current.id), loaded[:projects], gather_loose: within.nil?)
      send_data csv(built[:rows]), filename: "work-items.csv", type: "text/csv; charset=utf-8"
    end

    private

    def csv(rows)
      CSV.generate do |out|
        out << [t("planniq.projects.columns.id"), t("planniq.work_items.columns.project")] +
               %i[subject type status assignee priority due].map { |key| t("planniq.work_items.columns.#{key}") }
        rows.each do |row|
          out << [row[:id], row[:group], ("  " * row[:level]) + row[:subject].to_s, row[:type], row[:status], row[:assignee_name],
                  row[:priority], row[:due_text]].map { |value| safe(value) }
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
