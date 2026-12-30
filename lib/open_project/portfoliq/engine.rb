# frozen_string_literal: true

# SPDX-FileCopyrightText: 2026 Conduction B.V.
# SPDX-License-Identifier: EUPL-1.2

require "open_project/plugins"

module OpenProject
  module Portfoliq
    class Engine < ::Rails::Engine
      engine_name :openproject_portfoliq

      include OpenProject::Plugins::ActsAsOpEngine

      register "openproject-portfoliq",
               author_url: "https://github.com/ConductionNL/openproject-portfoliq",
               bundled: false,
               settings: { default: {} }
    end
  end
end
