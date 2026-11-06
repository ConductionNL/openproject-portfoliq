# frozen_string_literal: true

# What a sprint review brought (OpSprints): how many feedback items, and which stakeholders came.
class PlanniqSprintReviewNotes < ActiveRecord::Migration[7.1]
  def change
    add_column :planniq_sprint_notes, :feedback_items, :integer
    add_column :planniq_sprint_notes, :stakeholders, :string
  end
end
