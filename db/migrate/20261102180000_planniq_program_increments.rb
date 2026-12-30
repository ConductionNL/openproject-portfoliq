# frozen_string_literal: true

# Program increments of a train, the confidence votes at PI planning and the sprint changes an RTE decides on
# (change trains-and-pi). OpenProject keeps the trains (projects), the team sprints and the work items.
class PlanniqProgramIncrements < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_program_increments do |t|
      t.references :project, null: false, index: true, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.date :start_date, null: false
      t.integer :iterations, null: false, default: 5
      t.integer :weeks, null: false, default: 2
      t.integer :ip_weeks, null: false, default: 3
      t.timestamps
    end

    create_table :planniq_confidence_votes do |t|
      t.references :program_increment, null: false, foreign_key: { to_table: :planniq_program_increments, on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.integer :vote, null: false
      t.timestamps
    end
    add_index :planniq_confidence_votes, %i[program_increment_id user_id], unique: true, name: "index_planniq_votes_on_pi_and_user"

    create_table :planniq_sprint_changes do |t|
      t.references :program_increment, null: true, foreign_key: { to_table: :planniq_program_increments, on_delete: :nullify }
      t.references :sprint, null: false, foreign_key: { on_delete: :cascade }
      t.references :work_package, null: true, foreign_key: { on_delete: :nullify }
      t.references :requested_by, null: true, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :decided_by, null: true, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :kind, null: false
      t.integer :days, null: false
      t.string :state, null: false, default: "proposed"
      t.text :reason
      t.datetime :decided_at
      t.timestamps
    end
  end
end
