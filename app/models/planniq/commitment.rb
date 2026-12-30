# frozen_string_literal: true

module Planniq
  # An order placed but not yet invoiced: it counts in the forecast, not yet in spent.
  class Commitment < ::ApplicationRecord
    self.table_name = "planniq_commitments"

    belongs_to :project, class_name: "::Project"

    validates :number, :supplier, :amount, presence: true
    validates :amount, numericality: { greater_than: 0 }

    scope :open, -> { where(invoiced_on: nil) }
  end
end
