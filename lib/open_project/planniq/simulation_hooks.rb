# frozen_string_literal: true

module OpenProject
  module Planniq
    # The bar with the day and the way back to the simulation, in a simulation's project.
    class SimulationHooks < OpenProject::Hook::ViewListener
      render_on :view_layouts_base_body_bottom, partial: "planniq/simulations/bar"
    end
  end
end
