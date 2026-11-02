# frozen_string_literal: true

# What-if scenarios of Timelines (change timelines): drafts per person that move projects by a number of days
# without saving any date to the projects.
class PlanniqTimelineScenarios < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_timeline_scenarios do |t|
      t.references :user, null: false, index: true, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.jsonb :shifts, null: false, default: {}
      t.timestamps
    end
  end
end
