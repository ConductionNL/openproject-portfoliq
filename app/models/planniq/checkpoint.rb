# frozen_string_literal: true

module Planniq
  # A checkpoint report (PRINCE2): each team manager reports on a work package every Friday, against its tolerances.
  class Checkpoint < ::ApplicationRecord
    self.table_name = "planniq_checkpoints"

    belongs_to :project, class_name: "::Project"

    validates :package, :reported_on, presence: true

    def self.of(project) = where(project:).order(reported_on: :desc, id: :desc)
  end
end
