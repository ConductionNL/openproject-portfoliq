# frozen_string_literal: true

module Planniq
  # A stage of an Agifall project: the project board decides at its end and holds its time and cost tolerances; inside
  # it the team works in sprints. OpenProject's phases have no tolerances, so planniq keeps them.
  class Stage < ::ApplicationRecord
    self.table_name = "planniq_stages"

    belongs_to :project, class_name: "::Project"

    validates :name, presence: true

    def self.of(project) = where(project:).order(:position, :id)

    # The last day the time tolerance allows.
    def limit = ends_on && (ends_on + tolerance_days)
  end
end
