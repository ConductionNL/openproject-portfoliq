# frozen_string_literal: true

namespace :planniq do
  desc "Says which planniq, OpenProject and thematiq are running"
  task health: :environment do
    puts OpenProject::Planniq::Health.report.lines
  end
end
