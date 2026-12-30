# frozen_string_literal: true

# The way of working with stages and sprints is called Agifall everywhere; projects keep their value.
class PlanniqAgifallName < ActiveRecord::Migration[7.1]
  def up
    execute "UPDATE custom_options SET value = 'Agifall' WHERE value = 'Waterfall with sprints'"
  end

  def down
    execute "UPDATE custom_options SET value = 'Waterfall with sprints' WHERE value = 'Agifall'"
  end
end
