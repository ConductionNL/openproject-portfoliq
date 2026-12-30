# frozen_string_literal: true

# Who owns a report of Finances, how often it goes out, and when it last ran (OpFinances).
class PlanniqReportSettings < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_report_settings do |t|
      t.string :report, null: false, index: { unique: true }
      t.references :owner, null: true, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :schedule, null: false, default: ""
      t.datetime :last_run_at
      t.date :last_sent_on
    end
  end
end
