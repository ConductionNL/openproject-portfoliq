# frozen_string_literal: true

module Planniq
  # What a customer pays for a project: a fixed price in milestones, or time and material.
  class Contract < ::ApplicationRecord
    self.table_name = "planniq_contracts"
    KINDS = %w[fixed time].freeze

    belongs_to :project, class_name: "::Project"
    has_many :invoices, class_name: "Planniq::Invoice", dependent: :destroy

    validates :customer, presence: true
    validates :kind, inclusion: { in: KINDS }
  end
end
