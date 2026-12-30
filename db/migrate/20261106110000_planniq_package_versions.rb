# frozen_string_literal: true

# What a pipeline reports about a package version it published to Forgejo's registry (OpPackages): the run and commit
# that built it, its release, its alerts and what is inside it. The registry itself is Forgejo's.
class PlanniqPackageVersions < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_package_versions do |t|
      t.string :repo, null: false
      t.string :package, null: false
      t.string :version, null: false
      t.string :run
      t.string :commit_ref
      t.string :release
      t.integer :alerts, null: false, default: 0
      t.jsonb :inside, null: false, default: {}
      t.timestamps
      t.index %i[repo package version], unique: true
    end
  end
end
