# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The sums of customer billing. Plain Ruby: a contract answers kind, value and unbilled, an invoice amount, due_on and
    # paid_on.
    module Billing
      module_function

      # What can still be invoiced: the rest of a fixed price, or the hours worked and not yet billed.
      def to_invoice(contract, invoiced)
        contract.kind == "time" ? contract.unbilled.to_f : [contract.value.to_f - invoiced, 0].max
      end

      def invoiced(invoices) = invoices.sum { |invoice| invoice.amount.to_f }

      def paid(invoices) = invoices.select(&:paid_on).sum { |invoice| invoice.amount.to_f }

      def overdue(invoices, today: Date.today)
        invoices.reject(&:paid_on).select { |invoice| invoice.due_on && invoice.due_on < today }.sum { |invoice| invoice.amount.to_f }
      end

      # { project_id => what is open } from commitments answering project_id and amount.
      def committed(commitments)
        commitments.group_by(&:project_id).transform_values { |list| list.sum { |row| row.amount.to_f } }
      end
    end
  end
end
