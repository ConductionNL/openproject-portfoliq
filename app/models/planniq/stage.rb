# frozen_string_literal: true

module Planniq
  # A stage of an Agifall project: the project board decides at its end and holds its time and cost tolerances; inside
  # it the team works in sprints. OpenProject's phases have no tolerances, so planniq keeps them.
  class Stage < ::ApplicationRecord
    self.table_name = "planniq_stages"

    belongs_to :project, class_name: "::Project"

    validates :name, presence: true
    validate :figures_fit

    def problems
      OpenProject::Planniq::Agifall.problems(starts_on:, ends_on:, tolerance_days:, tolerance_percent:,
                                             money: [budget, actual_cost, forecast_cost])
    end

    def self.of(project) = where(project:).order(:position, :id)

    # The last day the time tolerance allows.
    def limit = ends_on && (ends_on + tolerance_days)

    private

    def figures_fit
      problems.each { |problem| errors.add(:base, problem) }
    end
  end
end
