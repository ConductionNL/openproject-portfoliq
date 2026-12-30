# frozen_string_literal: true

# How are we feeling today? (Home, 9 November 2026, ADR 0039): one mood per person per day. Who said what is never
# shown; Home shows the team's counts and the average of the last working days.
class PlanniqMoods < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_moods do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.date :day, null: false
      t.string :mood, null: false
      t.timestamps
    end
    add_index :planniq_moods, %i[user_id day], unique: true
  end
end
