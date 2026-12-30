# frozen_string_literal: true

# SPDX-FileCopyrightText: 2026 Conduction B.V.
# SPDX-License-Identifier: EUPL-1.2

require_relative "lib/open_project/portfoliq/version"

Gem::Specification.new do |s|
  s.name        = "openproject-portfoliq"
  s.version     = OpenProject::Portfoliq::VERSION
  s.authors     = ["Conduction"]
  s.email       = ["info@conduction.nl"]
  s.homepage    = "https://github.com/ConductionNL/openproject-portfoliq"
  s.summary     = "Portfolio planning for OpenProject Community edition"
  s.description = "Ways of working, levels from portfolio to team, steering pages, roadmaps, hours with approval " \
                  "and more, built on OpenProject's own projects and work packages. Community edition only."
  s.license     = "EUPL-1.2"

  s.required_ruby_version = ">= 3.3"

  s.files = Dir["{app,config,db,lib}/**/*", "LICENSE", "README.md", "CHANGELOG.md"]
  s.require_paths = ["lib"]

  s.metadata["source_code_uri"] = s.homepage
  s.metadata["bug_tracker_uri"] = "#{s.homepage}/issues"
  s.metadata["rubygems_mfa_required"] = "true"
end
