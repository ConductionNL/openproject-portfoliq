# frozen_string_literal: true

require "test_helper"
require "ostruct"
require "open_project/planniq/billing"

# The sums of customer billing and commitments.
class BillingTest < Minitest::Test
  B = OpenProject::Planniq::Billing

  def invoice(amount, due: nil, paid: nil) = OpenStruct.new(amount:, due_on: due && Date.parse(due), paid_on: paid && Date.parse(paid))

  def test_a_fixed_price_invoices_what_is_left
    assert_equal 74, B.to_invoice(OpenStruct.new(kind: "fixed", value: 186, unbilled: 0), 112)
    assert_equal 0, B.to_invoice(OpenStruct.new(kind: "fixed", value: 100, unbilled: 0), 120)
  end

  def test_time_and_material_invoices_the_unbilled_hours
    assert_equal 9.6, B.to_invoice(OpenStruct.new(kind: "time", value: 120, unbilled: 9.6), 41)
  end

  def test_invoiced_paid_and_overdue
    list = [invoice(30, due: "2026-10-01", paid: "2026-10-02"), invoice(20, due: "2026-10-01"), invoice(10, due: "2026-12-01")]
    today = Date.parse("2026-11-05")
    assert_equal 60, B.invoiced(list)
    assert_equal 30, B.paid(list)
    assert_equal 20, B.overdue(list, today:)
  end

  def test_commitments_add_up_per_project
    rows = [OpenStruct.new(project_id: 1, amount: 10), OpenStruct.new(project_id: 1, amount: 5), OpenStruct.new(project_id: 2, amount: 7)]
    assert_equal({ 1 => 15.0, 2 => 7.0 }, B.committed(rows))
  end
end
