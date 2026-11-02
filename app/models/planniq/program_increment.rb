# frozen_string_literal: true

module Planniq
  # A program increment of a train (change trains-and-pi): its iterations follow from start, count and weeks.
  class ProgramIncrement < ::ApplicationRecord
    self.table_name = "planniq_program_increments"

    belongs_to :project, class_name: "::Project"
    has_many :votes, class_name: "Planniq::ConfidenceVote", dependent: :delete_all
    has_many :sprint_changes, class_name: "Planniq::SprintChange", dependent: :nullify

    validates :name, presence: true

    def iteration_list = OpenProject::Planniq::Pi.iterations(start_date, count: iterations, weeks:, ip_weeks:)
    def end_date = iteration_list.last[:finish]

    # The PI of a train that holds a day, else the next one, else the last.
    def self.current_for(project, today: Date.today)
      list = where(project:).order(:start_date).to_a
      list.find { |pi| today >= pi.start_date && today <= pi.end_date } || list.find { |pi| pi.start_date > today } || list.last
    end
  end
end
