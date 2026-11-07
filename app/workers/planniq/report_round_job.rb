# frozen_string_literal: true

module Planniq
  # Sends the scheduled reports of Finances, at 06:00.
  class ReportRoundJob < ::ApplicationJob
    def perform = OpenProject::Planniq::ReportRound.run!
  end
end
