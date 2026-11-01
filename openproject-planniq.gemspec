# frozen_string_literal: true

require_relative "lib/open_project/planniq/version"

Gem::Specification.new do |s|
  s.name        = "openproject-planniq"
  s.version     = OpenProject::Planniq::VERSION
  s.authors     = ["Conduction"]
  s.email       = ["info@conduction.nl"]
  s.homepage    = "https://github.com/ConductionNL/openproject-planniq"
  s.summary     = "Portfolios, scaled agile and delivery for OpenProject: the business logic of the OpenProject twin"
  s.description = "Adds what the OpenProject twin designs and OpenProject does not have: portfolios and programs as projects " \
                  "with a level, release trains and Scrum teams, value streams as labels, lean budgets with guardrails, " \
                  "goals with key results and delivery from Forgejo. The look comes from openproject-thematiq; this plugin has none of its own."
  s.license     = "EUPL-1.2"

  s.required_ruby_version = ">= 3.3"

  s.files = Dir["{app,config,db,frontend,lib}/**/*", "LICENSE", "README.md", "CHANGELOG.md"]
  s.require_paths = ["lib"]

  s.metadata["source_code_uri"] = s.homepage
  s.metadata["bug_tracker_uri"] = "#{s.homepage}/issues"
  s.metadata["rubygems_mfa_required"] = "true"
end
