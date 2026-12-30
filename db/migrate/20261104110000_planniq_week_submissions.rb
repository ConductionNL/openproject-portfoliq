# frozen_string_literal: true

# A person's week of hours on a project, handed in to its lead (OpTimeCosts): submitted, approved or sent back.
class PlanniqWeekSubmissions < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_week_submissions do |t|
      t.references :project, null: false, index: true, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.date :monday, null: false
      t.string :state, null: false, default: "submitted"
      t.bigint :decided_by_id
      t.timestamps
      t.index %i[project_id user_id monday], unique: true, name: "index_planniq_week_submissions_unique"
    end
  end
end
