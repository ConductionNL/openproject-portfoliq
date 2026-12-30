# frozen_string_literal: true

namespace :planniq do
  desc "Makes the global role Simulation trainer, on a simulation server"
  task simulation_setup: :environment do
    role = ::GlobalRole.find_or_create_by!(name: "Simulation trainer")
    role.add_permission!(:view_simulation_runs) unless role.has_permission?(:view_simulation_runs)
    puts "Role #{role.name} is ready. Give it to a trainer under Administration, Users."
  end

  desc "Says which planniq, OpenProject and thematiq are running"
  task health: :environment do
    puts OpenProject::Planniq::Health.report.lines
  end

  desc "Creates the project attributes Portfolio level and Way of working when missing, and gives existing " \
       "workspaces a level: Project at the top, Subproject under a project"
  task seed: :environment do
    attributes = OpenProject::Planniq::Attributes
    settings = attributes.seed!
    OpenProject::Planniq::LifeCycle.seed_definitions!
    OpenProject::Planniq::AgilePages.seed!
    OpenProject::Planniq::PiPages.seed!
    OpenProject::Planniq::ValueStreams.seed!
    OpenProject::Planniq::GoalsPage.seed!
    OpenProject::Planniq::DecidePages.seed!
    OpenProject::Planniq::DeskPage.seed!
    OpenProject::Planniq::AdminPages.seed!
    count = 0
    Project.where(workspace_type: "project").find_each do |project|
      next if attributes.value_key(project, :level, settings)

      attributes.assign(project, :level, project.parent_id ? "subproject" : "project", settings)
      count += 1 if project.save(validate: false)
    end
    puts "Portfolio level and Way of working are in place; #{count} workspaces got a level."
  end
end

namespace :planniq do
  desc "Fills an empty instance with the twin's example organisation: rake planniq:demo[schleswig_holstein] or " \
       "planniq:demo[european_commission]; FORCE=1 adds it to an instance that already holds projects"
  task :demo, [:organisation] => :environment do |_task, args|
    organisation = args[:organisation].presence || "schleswig_holstein"
    OpenProject::Planniq::Demo.run!(organisation, force: ENV["FORCE"] == "1").each { |line| puts line }
  rescue OpenProject::Planniq::Demo::Refused => e
    abort e.message
  end

  desc "Fills the instance with the Ministry of Digital Affairs of the twin (ADR 0039); PURGE=1 first deletes every " \
       "project, every person but admin and tester, and planniq's records"
  task ministry: :environment do
    OpenProject::Planniq::MinistrySeed.run!(purge: ENV["PURGE"] == "1").each { |line| puts line }
  end

  desc "Moves the demo's dates forward to this week, in whole weeks; WEEKS=n moves by n weeks (the first time)"
  task demo_refresh: :environment do
    weeks = OpenProject::Planniq::DemoClock.refresh!(weeks: ENV["WEEKS"].presence)
    puts "The demo moved #{weeks} weeks forward."
  end

  desc "Adds the twin's decisions with their approvers, intake requests and logs"
  task demo_decisions: :environment do
    report = []
    Project.transaction { OpenProject::Planniq::Demo.seed_decisions(report) }
    report.each { |line| puts line }
  end

  desc "Adds the deploys and tests of the twin"
  task demo_delivery: :environment do
    report = []
    Project.transaction { OpenProject::Planniq::Demo.seed_delivery(report) }
    report.each { |line| puts line }
  end

  desc "Adds the news of the twin, with their images and comments"
  task demo_news: :environment do
    report = []
    Project.transaction { OpenProject::Planniq::Demo.seed_news(report) }
    report.each { |line| puts line }
  end

  desc "Adds the service desk of the twin"
  task demo_desk: :environment do
    report = []
    Project.transaction { OpenProject::Planniq::Demo.seed_desk(report) }
    report.each { |line| puts line }
  end

  desc "Makes the twin's people older than new, gives them their job titles, colours the types and statuses, archives OpenProject's sample projects, gives Olivia the twin's view, starts Olivia Brandt's Home with OpHome's widgets, and fills her week"
  task demo_people: :environment do
    report = []
    OpenProject::Planniq::Demo.seed_people(report)
    OpenProject::Planniq::Demo.seed_job_titles(report)
    OpenProject::Planniq::Demo.seed_colours(report)
    OpenProject::Planniq::Demo.archive_samples(report)
    OpenProject::Planniq::Demo.seed_decisions(report)
    OpenProject::Planniq::Demo.seed_more_trains(report)
    OpenProject::Planniq::Demo.seed_olivia(report)
    OpenProject::Planniq::PeopleSeed.seed!(report)
    OpenProject::Planniq::Demo.seed_work_item_details(report)
    OpenProject::Planniq::Demo.seed_netzausbau_phases(report)
    OpenProject::Planniq::Demo.seed_agifall(report)
    OpenProject::Planniq::Demo.seed_agifall_lead(report)
    OpenProject::Planniq::Demo.seed_agifall_milestone(report)
    OpenProject::Planniq::Demo.seed_boards(report)
    OpenProject::Planniq::Demo.seed_wiki_starts(report)
    OpenProject::Planniq::Demo.seed_review_agenda(report)
    OpenProject::Planniq::Demo.seed_review_people(report)
    OpenProject::Planniq::Demo.seed_train_items(report)
    OpenProject::Planniq::Demo.seed_risk_details(report)
    OpenProject::Planniq::Demo.seed_waterfall(report)
    OpenProject::Planniq::Demo.seed_sprint_partly(report)
    OpenProject::Planniq::Demo.seed_booking_dates(report)
    OpenProject::Planniq::Demo.seed_progress(report)
    OpenProject::Planniq::Demo.seed_critical_path(report)
    OpenProject::Planniq::Demo.seed_report_settings(report)
    OpenProject::Planniq::Demo.seed_sprint_reviews(report)
    OpenProject::Planniq::Demo.seed_kanban_views(report)
    OpenProject::Planniq::Demo.seed_test_plans(report)
    OpenProject::Planniq::Demo.seed_request_briefs(report)
    OpenProject::Planniq::Demo.seed_stage_costs(report)
    OpenProject::Planniq::Demo.seed_invited_member(report)
    OpenProject::Planniq::Demo.seed_art_teams(report)
    OpenProject::Planniq::Demo.seed_team_events(report)
    OpenProject::Planniq::Demo.seed_portfolio_fields(report)
    OpenProject::Planniq::Demo.seed_tranches(report)
    OpenProject::Planniq::Demo.seed_project_admin(report)
    OpenProject::Planniq::Demo.seed_portfolio_pis(report)
    OpenProject::Planniq::Demo.seed_spread_hours(report)
    OpenProject::Planniq::Demo.seed_billing(report)
    OpenProject::Planniq::Demo.seed_report_extras(report)
    OpenProject::Planniq::Demo.seed_notifications(report)
    OpenProject::Planniq::Demo.seed_notification_details(report)
    OpenProject::Planniq::Demo.seed_dashboards(report)
    OpenProject::Planniq::Demo.seed_history(report)
    OpenProject::Planniq::Demo.seed_releases(report)
    OpenProject::Planniq::Demo.seed_finances(report)
    OpenProject::Planniq::Demo.seed_organisations(report)
    OpenProject::Planniq::Demo.seed_registers(report)
    OpenProject::Planniq::Demo.seed_customers(report)
    OpenProject::Planniq::Demo.seed_profiles(report)
    OpenProject::Planniq::Demo.seed_authors(report)
    OpenProject::Planniq::Demo.seed_decision_dates(report)
    OpenProject::Planniq::Demo.seed_release_scope(report)
    OpenProject::Planniq::Demo.seed_shipping(report)
    OpenProject::Planniq::Demo.seed_packages(report)
    OpenProject::Planniq::Demo.seed_homes(report)
    OpenProject::Planniq::Demo.seed_fresh_dates(report)
    OpenProject::Planniq::Demo.seed_sprint_rows(report)
    OpenProject::Planniq::Demo.seed_northwind_phases(report)
    OpenProject::Planniq::Demo.seed_week(report)
    OpenProject::Planniq::Demo.seed_meetings(report)
    report.each { |line| puts line }
  end

  desc "Adds the demo workflows"
  task demo_workflows: :environment do
    report = []
    OpenProject::Planniq::Demo.seed_workflows(report)
    OpenProject::Planniq::WorkflowsPage.seed_e2e!
    report.each { |line| puts line }
  end

  desc "Adds the shared report dashboards of the twin"
  task demo_dashboards: :environment do
    report = []
    OpenProject::Planniq::Demo.seed_dashboards(report)
    report.each { |line| puts line }
  end

  desc "Adds people's availability, time off and allocations, and the open roles"
  task demo_resources: :environment do
    report = []
    Project.transaction { OpenProject::Planniq::Demo.seed_resources(report) }
    report.each { |line| puts line }
  end

  desc "Adds the budgets of the twin's projects and the portfolios' lean budgets"
  task demo_finances: :environment do
    report = []
    Project.transaction { OpenProject::Planniq::Demo.seed_finances(report) }
    report.each { |line| puts line }
  end

  desc "Adds the twin's strategic goals with their key results, links and check-ins"
  task demo_goals: :environment do
    report = []
    Project.transaction { OpenProject::Planniq::Demo.seed_goals(report) }
    report.each { |line| puts line }
  end

  desc "Gives the twin's trains their value stream, from the label their note names"
  task demo_streams: :environment do
    report = []
    Project.transaction { OpenProject::Planniq::Demo.label_streams(report) }
    report.each { |line| puts line }
  end

  desc "Adds the program increments of the twin's trains to an instance seeded with planniq:demo before they existed"
  task demo_pi: :environment do
    report = []
    Project.transaction { OpenProject::Planniq::Demo.seed_pi(report) }
    report.each { |line| puts line }
  end

  desc "Adds the sprints of the twin's Scrum teams to an instance seeded with planniq:demo before they existed"
  task demo_sprints: :environment do
    report = []
    Project.transaction { OpenProject::Planniq::Demo.seed_sprints(report) }
    report.each { |line| puts line }
  end
end
