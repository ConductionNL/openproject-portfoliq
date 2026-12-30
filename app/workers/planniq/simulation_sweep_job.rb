# frozen_string_literal: true

module Planniq
  # Clears simulations nobody touched for a month, at 03:00. Does nothing outside a simulation server.
  class SimulationSweepJob < ::ApplicationJob
    def perform = OpenProject::Planniq::SimulationRuns.sweep!
  end
end
