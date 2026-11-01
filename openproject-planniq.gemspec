# frozen_string_literal: true

require_relative "lib/open_project/planniq/version"

Gem::Specification.new do |s|
  s.name        = "openproject-planniq"
  s.version     = OpenProject::Planniq::VERSION
  s.authors     = ["Conduction"]
  s.email       = ["info@conduction.nl"]
  s.homepage    = "https://github.com/ConductionNL/openproject-planniq"
  s.summary     = "Teams, ways of working and delivery for OpenProject: the business logic of the OpenProject twin"
  s.description = "Adds what the OpenProject twin designs and OpenProject's Community edition does not have: projects and " \
                  "long-lived Scrum and Kanban teams with a level and hierarchy rules, a way of working per project, and delivery from Forgejo. " \
                  "Portfolio management, trains and goals stay OpenProject's Enterprise features. The look comes from openproject-thematiq; this plugin has none of its own."
  s.license     = "EUPL-1.2"

  s.required_ruby_version = ">= 3.3"

  s.files = Dir["{app,config,db,frontend,lib}/**/*", "LICENSE", "README.md", "CHANGELOG.md"]
  s.require_paths = ["lib"]

  s.metadata["source_code_uri"] = s.homepage
  s.metadata["bug_tracker_uri"] = "#{s.homepage}/issues"
  s.metadata["rubygems_mfa_required"] = "true"
end
