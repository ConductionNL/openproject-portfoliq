# frozen_string_literal: true

require "open_project/planniq/version"

module OpenProject
  # The business logic of the OpenProject twin: what the designs in ConductionNL design-system
  # (screens-src/zuiddrecht/Op*.dc.html) show and OpenProject does not have. The look is thematiq's, never this plugin's.
  #
  # Layout of this namespace. Each part is built from an OpenSpec change in design-system; until its change is
  # approved, the part does not exist here.
  #   OpenProject::Planniq::Engine      the Rails engine and plugin registration
  #   OpenProject::Planniq::Health      what the plugin reports about itself: version, OpenProject, parts loaded
  #   OpenProject::Planniq::Compatible  the OpenProject releases the plugin was tested on
  module Planniq
    ROOT = File.expand_path("../..", __dir__)

    require "open_project/planniq/compatible"
    require "open_project/planniq/health"
    require "open_project/planniq/hierarchy"
    require "open_project/planniq/ways_of_working"

    require "open_project/planniq/engine" if defined?(::Rails::Engine)

    # The kind of a workspace in the twin's words ("Portfolio", "Release train", "Scrum team", ...), or nil when it has
    # none. Thematiq's project switcher shows it in place of "Project" when this method is defined (OpNav).
    def self.level_label(project)
      return nil unless defined?(Attributes)

      Hierarchy.label(Attributes.kind_of(project))
    rescue StandardError
      nil
    end
  end
end
