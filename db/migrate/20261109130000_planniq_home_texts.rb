# frozen_string_literal: true

# The welcome widget on Home is each person's to edit (9 November 2026, ADR 0039): their own title and text, kept with
# their Home; without them the administrator's welcome shows.
class PlanniqHomeTexts < ActiveRecord::Migration[7.1]
  def change
    add_column :planniq_home_layouts, :text_title, :string
    add_column :planniq_home_layouts, :text_body, :text
  end
end
