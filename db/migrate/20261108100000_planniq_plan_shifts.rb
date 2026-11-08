# frozen_string_literal: true

# Planned hours a person moved from one day to another in My hours (OpResources): the allocation stays a number of
# hours a week; a shift says that part of one day's share now falls on another day.
class PlanniqPlanShifts < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_plan_shifts do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.date :from_date, null: false
      t.date :to_date, null: false
      t.decimal :hours, precision: 6, scale: 2, null: false
      t.timestamps
    end
  end
end
