# frozen_string_literal: true

require_relative "lib/open_project/planniq/version"

Gem::Specification.new do |s|
  s.name        = "openproject-planniq"
  s.version     = OpenProject::Planniq::VERSION
  s.authors     = ["Conduction"]
  s.email       = ["info@conduction.nl"]
  s.homepage    = "https://design-system.conduction.nl"
  s.summary     = "Scaled agile, goals and delivery for OpenProject: the business logic of the OpenProject twin"
  s.description = "Adds what the OpenProject twin designs and OpenProject Enterprise does not have: release and solution trains, " \
                  "Scrum and Kanban teams, value streams, lean budgets, goals, PI planning, intake, workflows, a service desk and delivery from Forgejo, " \
                  "on top of OpenProject's own portfolios and programs. The look comes from openproject-thematiq; this plugin has none of its own."
  s.license     = "EUPL-1.2"

  s.required_ruby_version = ">= 3.3"

  s.files = Dir["{app,config,db,frontend,lib}/**/*", "LICENSE", "README.md", "CHANGELOG.md"]
  s.require_paths = ["lib"]

  s.metadata["source_code_uri"] = s.homepage
  s.metadata["bug_tracker_uri"] = "#{s.homepage}/issues"
  s.metadata["rubygems_mfa_required"] = "true"
end
