# frozen_string_literal: true

# A dashboard belongs to Reports or to Finances. In Finances its layout is the list of widgets it shows.
class PlanniqDashboardArea < ActiveRecord::Migration[7.1]
  def change
    add_column :planniq_dashboards, :area, :string, null: false, default: "reports"
  end
end
