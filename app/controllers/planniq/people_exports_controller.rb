# frozen_string_literal: true

require "csv"

module Planniq
  # People as CSV, with the columns and the search and filter of the page (OpPeople's Export). Rates and cost only
  # for who may see them, as on the page.
  class PeopleExportsController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :show

    def show
      filter = OpenProject::Planniq::People::FILTERS.include?(params[:filter].to_s) ? params[:filter].to_s : "all"
      data = OpenProject::Planniq::PeoplePage.load(User.current, query: params[:q].to_s.strip, filter:)
      send_data csv(data), filename: "people.csv", type: "text/csv; charset=utf-8"
    end

    private

    def csv(data)
      CSV.generate do |out|
        head = %i[id person title mail home roles allocated].map { |key| t("planniq.people.columns.#{key}") }
        head += [t("planniq.people.rate"), t("planniq.people.cost", quarter: data[:quarter])] if data[:rates]
        out << head
        data[:people].each do |p|
          row = [p[:id], p[:name], p[:title], p[:mail], p[:home], p[:roles].map { |r| "#{r[:role]} · #{r[:project]}" }.join("; "),
                 p[:allocated]]
          row += [p[:rate]&.round, p[:cost]] if data[:rates]
          out << row.map { |value| safe(value) }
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
