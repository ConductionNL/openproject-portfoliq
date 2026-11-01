# frozen_string_literal: true

namespace :planniq do
  desc "Says which planniq, OpenProject and thematiq are running"
  task health: :environment do
    puts OpenProject::Planniq::Health.report.lines
  end

  desc "Creates the project attributes Portfolio level and Way of working when missing, and gives existing " \
       "workspaces a level: Project at the top, Subproject under a project"
  task seed: :environment do
    attributes = OpenProject::Planniq::Attributes
    settings = attributes.seed!
    count = 0
    Project.where(workspace_type: "project").find_each do |project|
      next if attributes.value_key(project, :level, settings)

      attributes.assign(project, :level, project.parent_id ? "subproject" : "project", settings)
      count += 1 if project.save(validate: false)
    end
    puts "Portfolio level and Way of working are in place; #{count} workspaces got a level."
  end
end
