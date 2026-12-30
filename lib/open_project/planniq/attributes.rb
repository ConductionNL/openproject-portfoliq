# frozen_string_literal: true

module OpenProject
  module Planniq
    # The project attributes planniq owns (ADR 0017, ADR 0024): Portfolio level and Way of working, list attributes
    # active for every workspace, and Lead, a user (change projects-list), in a section of their own. Planniq finds them, and each of their values, by the ids it keeps
    # in its plugin settings under fixed keys, never by name, so an administrator may rename or translate them.
    #
    #   level_field, level_options: { "release_train" => <custom option id>, ... }
    #   way_field,   way_options:   { "scrum" => <custom option id>, ... }
    #   lead_field
    module Attributes
      FIELDS = {
        level: { name: "Portfolio level", values: Hierarchy::LEVELS.to_h { |key| [key, Hierarchy.label(key)] } },
        way: { name: "Way of working", values: WaysOfWorking::WAYS.to_h { |way| [way.key, way.label] } }
      }.freeze
      LEAD = "Lead"
      MANAGER = "Portfolio manager"
      NEXT_BOARD = "Next board"
      DELIVERS_FOR = "Delivers for"
      SECTION = "Way of working and level"

      class << self
        # Creates what is missing and keeps what is there. Safe to run again: rake planniq:seed and the migration call it.
        def seed!
          settings = read
          section = ::ProjectCustomFieldSection.find_by(id: settings["section"]) ||
                    ::ProjectCustomFieldSection.create!(name: SECTION)
          settings["section"] = section.id
          FIELDS.each do |key, spec|
            field = field_for(settings, key) || create_field(spec[:name], section)
            settings["#{key}_field"] = field.id
            merge_kanban_teams!(field, settings) if key == :level
            settings["#{key}_options"] = options_for(field, settings["#{key}_options"] || {}, spec[:values])
          end
          settings["lead_field"] = (field_for(settings, :lead) || create_field(LEAD, section, format: "user")).id
          settings["manager_field"] = (field_for(settings, :manager) || create_field(MANAGER, section, format: "user")).id
          settings["next_board_field"] = (field_for(settings, :next_board) || create_field(NEXT_BOARD, section, format: "date")).id
          settings["delivers_for_field"] = (field_for(settings, :delivers_for) || create_field(DELIVERS_FOR, section, format: "string")).id
          write(settings)
          settings
        end

        # The key of the option a workspace has for a field (:release_train, :scrum, ...), or nil.
        def value_key(project, key, settings = read)
          id = settings["#{key}_field"]
          return if id.blank?

          found = project.custom_field_values.find { |v| v.custom_field_id == id }
          # Outside a request (rake, a runner) OpenProject shows no project attributes to the anonymous user; the
          # stored value is then read directly, so a seed never takes a set level for a missing one.
          value = if found then found.value
                  elsif project.persisted? then ::CustomValue.find_by(customized_type: "Project", customized_id: project.id, custom_field_id: id)&.value
                  end
          (settings["#{key}_options"] || {}).key(value.to_i)&.to_sym if value.present?
        end

        # A simple project only holds work items (10 November 2026): planniq adds no pages to its menu.
        def simple?(project) = kind_of(project)&.to_sym == :simple_project

        # The kind of a workspace for the hierarchy rules: OpenProject's portfolio or program, else planniq's level.
        def kind_of(project, settings = read)
          return nil if project.nil?
          return project.workspace_type.to_sym if %w[portfolio program].include?(project.workspace_type.to_s)

          value_key(project, :level, settings)
        end

        # A project attribute as it is stored, whoever asks: nil when empty.
        def stored(project, key, settings = read)
          id = settings["#{key}_field"]
          id.present? ? ::CustomValue.find_by(customized_type: "Project", customized_id: project.id, custom_field_id: id)&.value.presence : nil
        end

        # Stores a project attribute without saving the project.
        def store!(project, key, value, settings = read)
          # Not validated: a person field only allows the project's members, and a portfolio's manager need not be one.
          record = ::CustomValue.find_or_initialize_by(customized_type: "Project", customized_id: project.id, custom_field_id: settings["#{key}_field"])
          record.value = value.to_s
          record.save!(validate: false)
        end

        # The id of the lead of a workspace, or nil.
        def lead_id(project, settings = read)
          id = settings["lead_field"]
          return if id.blank?

          found = project.custom_field_values.find { |v| v.custom_field_id == id }
          value = found ? found.value : (project.persisted? && ::CustomValue.find_by(customized_type: "Project", customized_id: project.id, custom_field_id: id)&.value)
          value.presence&.to_i
        end

        # Sets the option of a field on an unsaved or saved workspace.
        def assign(project, key, option_key, settings = read)
          id = settings["#{key}_field"]
          option = (settings["#{key}_options"] || {})[option_key.to_s]
          return if id.blank? || option.blank?

          project.custom_field_values = { id => option.to_s }
        end

        def read
          value = Setting.plugin_openproject_planniq
          (value.respond_to?(:to_h) ? value.to_h : {}).deep_stringify_keys
        rescue StandardError
          {}
        end

        private

        def write(settings)
          Setting.plugin_openproject_planniq = settings
        end

        def field_for(settings, key)
          ::ProjectCustomField.find_by(id: settings["#{key}_field"])
        end

        def create_field(name, section, format: "list")
          ::ProjectCustomField.create!(name:, field_format: format, is_for_all: true, is_required: false,
                                       multi_value: false, admin_only: false, project_custom_field_section: section)
        end

        # There is no Kanban team level any more (12 November 2026): a Kanban team becomes a Scrum team that works in
        # Kanban, and the option goes.
        def merge_kanban_teams!(field, settings)
          options = settings["level_options"] || {}
          kanban = options.delete("kanban_team")
          return if kanban.blank?

          scrum = options["scrum_team"]
          ::CustomValue.where(custom_field_id: field.id, value: kanban.to_s).update_all(value: scrum.to_s) if scrum.present?
          ::CustomOption.where(id: kanban, custom_field_id: field.id).delete_all if scrum.present?
        end

        # { "release_train" => id, ... }: the stored option when it still exists, else a new option with the label.
        def options_for(field, stored, values)
          existing = field.custom_options.index_by(&:id)
          values.each_with_index.to_h do |(key, label), position|
            option = existing[stored[key.to_s].to_i] || field.custom_options.create!(value: label, position: position + 1)
            [key.to_s, option.id]
          end
        end
      end
    end
  end
end
