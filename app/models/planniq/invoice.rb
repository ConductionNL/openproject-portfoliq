# frozen_string_literal: true

module Planniq
  # An invoice to a customer, paid or not.
  class Invoice < ::ApplicationRecord
    self.table_name = "planniq_invoices"

    belongs_to :contract, class_name: "Planniq::Contract"

    validates :issued_on, :amount, presence: true
    validates :amount, numericality: { greater_than: 0 }
  end
end
