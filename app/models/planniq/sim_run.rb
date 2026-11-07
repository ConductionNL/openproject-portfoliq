# frozen_string_literal: true

module Planniq
  # One person's simulation: its project, the day of its clock, what passed and what was chosen.
  class SimRun < ::ApplicationRecord
    self.table_name = "planniq_sim_runs"

    belongs_to :user, class_name: "::User"
    belongs_to :project, class_name: "::Project", optional: true

    def scenario_data = OpenProject::Planniq::Simulation.scenario(scenario)

    def finished? = state == "finished"
  end
end
