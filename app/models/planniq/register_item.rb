# frozen_string_literal: true

module Planniq
  # One line of what a project or program keeps on its overview: a benefit, a line of the phase-exit checklist, an
  # artefact, a dependency or a member of its board.
  class RegisterItem < ::ApplicationRecord
    self.table_name = "planniq_register_items"
    KINDS = %w[benefit check artefact dependency board tolerance].freeze

    belongs_to :project, class_name: "::Project"

    validates :kind, inclusion: { in: KINDS }
    validates :name, presence: true

    # { kind => items in order } of a project.
    def self.of(project) = where(project:).order(:position, :id).group_by(&:kind)
  end
end
