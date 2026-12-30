# frozen_string_literal: true

# A sprint's goal can be partly met (OpSprints), beside met and not met.
class PlanniqSprintGoalPartly < ActiveRecord::Migration[7.1]
  def change
    add_column :planniq_sprint_notes, :goal_partly, :boolean, null: false, default: false
  end
end
