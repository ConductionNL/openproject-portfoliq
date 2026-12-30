# frozen_string_literal: true

# Creates the project attributes Portfolio level and Way of working (change portfolio-levels-and-hierarchy). The work
# is in OpenProject::Planniq::Attributes.seed!, which rake planniq:seed runs too; it creates only what is missing.
class PlanniqProjectAttributes < ActiveRecord::Migration[7.1]
  def up
    OpenProject::Planniq::Attributes.seed!
  end

  # Removes the two attributes with their values on every workspace, and the section when nothing else is in it.
  def down
    settings = OpenProject::Planniq::Attributes.read
    ProjectCustomField.where(id: [settings["level_field"], settings["way_field"]].compact).destroy_all
    section = ProjectCustomFieldSection.find_by(id: settings["section"])
    section.destroy if section && section.custom_fields.none?
    Setting.plugin_openproject_planniq = settings.except("section", "level_field", "level_options", "way_field", "way_options")
  end
end
