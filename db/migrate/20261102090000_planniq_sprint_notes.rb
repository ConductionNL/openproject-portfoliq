# frozen_string_literal: true

# What planniq adds to OpenProject's own sprints (change boards-backlogs-teams): the team's capacity in points, whether
# the goal was met and the action the retrospective agreed. OpenProject keeps the sprint, its dates and its goal.
class PlanniqSprintNotes < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_sprint_notes do |t|
      t.references :sprint, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.integer :capacity
      t.boolean :goal_met
      t.text :retro_action
      t.timestamps
    end
  end
end
