# frozen_string_literal: true

# Which project a Scrum team delivers for (OpTeam), as a project attribute.
class PlanniqDeliversFor < ActiveRecord::Migration[7.1]
  def up = OpenProject::Planniq::Attributes.seed!

  def down; end
end
