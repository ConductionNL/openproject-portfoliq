# frozen_string_literal: true

require "yaml"
require "securerandom"

module OpenProject
  module Planniq
    # The twin's example organisations in a running OpenProject (change demo-data, ADR 0020): their portfolios,
    # programs, trains, teams and projects with the twin's IDs where they are free, their levels, ways of working,
    # leads with their roles, members, statuses, progress and finish dates, so a built page can be put next to its
    # screen. The data is db/demo/<organisation>.yml, taken once from the twin's screens.
    #
    # It refuses an instance that holds more than OpenProject's own demo projects, unless forced, and it never
    # changes a project it did not make: a project whose identifier exists is left alone.
    module Demo
      ROOT = File.expand_path("../../../db/demo", __dir__)
      ORGANISATIONS = %w[schleswig_holstein european_commission].freeze
      # OpenProject's own demo projects; an instance with only these counts as empty.
      CORE_DEMO = %w[demo-project your-scrum-project].freeze
      MEMBER_ROLE = "Member"
      DG_FIELD = "DG"
      # The object guide every project's wiki gets when it has none of its own (ADR 0034).
      GUIDE = "object-guide-nrl.md"
      GUIDE_TITLE = "OpenProject object guide"

      Refused = Class.new(StandardError)

      class << self
        def fixture(organisation)
          raise ArgumentError, "unknown organisation #{organisation}" unless ORGANISATIONS.include?(organisation.to_s)

          YAML.safe_load_file(File.join(ROOT, "#{organisation}.yml"), permitted_classes: [Date])
        end

        # Plain Ruby, tested without Rails: what the seed makes of a project row. The note of the twin starts with
        # the member count, which planniq's list writes itself, so the explanation is the rest.
        def explanation(note)
          note.to_s.sub(/\A\d+ (?:members?|people from \d+ home teams?) · /, "").strip
        end

        def members_wanted(note)
          note.to_s[/\A(\d+) (?:members?|people)/, 1]&.to_i || 3
        end

        def identifier(name)
          name.to_s.unicode_normalize(:nfkd).encode("ASCII", invalid: :replace, undef: :replace, replace: "")
              .downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")[0, 100]
        end

        # Parents before children: portfolios first, then projects in the order of the fixture, which is the twin's.
        def plan(data)
          data["portfolios"].map { |p| p.merge("kind" => "portfolio") } + data["projects"]
        end

        # Fills the instance. Returns a list of what it did. Needs Rails.
        def run!(organisation, force: false)
          data = fixture(organisation)
          refuse_unless_empty! unless force
          settings = Attributes.seed!
          dg = data["portfolios"].any? { |p| p["dg"] } ? dg_field(data) : nil
          report = []
          ids = {}
          # All or nothing: a run that fails leaves no half-made projects that a next run would keep.
          ::Project.transaction do
            seed_rows(data, ids, settings, dg, report)
            seed_wiki(data, report) if organisation.to_s == "schleswig_holstein"
            seed_work_items(organisation, report)
            seed_sprints(report) if organisation.to_s == "schleswig_holstein"
            seed_pi(report)
            label_streams(report)
            seed_goals(report)
            seed_finances(report)
            seed_resources(report)
            seed_dashboards(report)
            seed_decisions(report)
            seed_workflows(report)
            seed_desk(report)
            seed_delivery(report)
            seed_news(report)
            menu_modules(report)
            seed_people(report)
            seed_job_titles(report)
            seed_colours(report)
            archive_samples(report)
            seed_customers(report)
            seed_profiles(report)
            seed_authors(report)
            seed_work_item_details(report)
            seed_boards(report)
            seed_wiki_starts(report)
            seed_review_agenda(report)
            seed_review_people(report)
            seed_train_items(report)
            seed_risk_details(report)
            seed_waterfall(report)
            seed_sprint_partly(report)
            seed_booking_dates(report)
            seed_no_gravatar(report)
            seed_progress(report)
            seed_critical_path(report)
            seed_report_settings(report)
            DemoClock.stamp!
            seed_sprint_reviews(report)
            seed_kanban_views(report)
            seed_test_plans(report)
            seed_request_briefs(report)
            seed_invited_member(report)
            seed_art_teams(report)
            seed_team_events(report)
            seed_portfolio_fields(report)
            seed_tranches(report)
            seed_project_admin(report)
            seed_portfolio_pis(report)
            seed_spread_hours(report)
            seed_stage_costs(report)
            seed_billing(report)
            seed_report_extras(report)
            seed_decision_dates(report)
            seed_roadmap_dates(report)
            seed_moods(report)
            seed_ginas_project(report)
            seed_ginas_board(report)
            seed_more_wikis(report)
            seed_release_scope(report)
            seed_shipping(report)
            seed_packages(report)
            seed_homes(report)
            seed_fresh_dates(report)
            seed_sprint_rows(report)
            seed_northwind_phases(report)
            seed_netzausbau_phases(report)
            seed_portfolio_phases(report)
            seed_agifall(report)
            seed_agifall_lead(report)
            seed_agifall_milestone(report)
            seed_meetings(report)
            seed_more_trains(report)
            seed_olivia(report)
            PeopleSeed.seed!(report)
            seed_notifications(report)
            seed_notification_details(report)
            seed_history(report)
            seed_releases(report)
            seed_organisations(report)
            seed_registers(report)
            seed_week(report)
          end
          reset_sequence!
          report
        end

        # The dates of sprint number in a cadence of two weeks; the running sprint holds today and is at least four
        # days under way. Plain Ruby.
        def sprint_dates(number, running:, today: Date.today)
          day = today - 4
          monday = day - (day.cwday - 1)
          start = monday + ((number - running) * 14)
          [start, start + 11]
        end

        def sprint_status(number, running)
          return "completed" if number < running

          number == running ? "active" : "in_planning"
        end

        # The working day of a sprint that starts on a Monday: day 1 is the Monday.
        def sprint_working_day(start, day)
          date = start
          (day - 1).times { date += 1; date += 1 while date.saturday? || date.sunday? }
          date
        end

        # The sprints of the twin's Scrum teams (db/demo/sprints.yml): OpenProject's own sprints with their goals,
        # planniq's capacity, goal met and retrospective action, the items with story points, the ranked product
        # backlog with Ready, the members with their hours. A team that already has sprints is left alone. Needs Rails.
        def seed_sprints(report, today: Date.today)
          AgilePages.seed!
          ready = AgilePages.ready_field
          YAML.safe_load_file(File.join(ROOT, "sprints.yml"))["teams"].each do |team|
            project = ::Project.find_by(identifier: identifier(team["project"]))
            next report << "sprints skipped for #{team['project']}: no such project" unless project
            next report << "sprints of #{project.name}: kept" if ::Sprint.where(project:).exists?

            project.enabled_module_names = project.enabled_module_names | %w[backlogs board_view work_package_tracking time_tracking]
            attach_types(project)
            team["members"].each { |m| (user = person(m["name"])) && add_member(project, user, role(m["role"])) }
            running = nil
            team["sprints"].each do |row|
              start, finish = sprint_dates(row["number"], running: team["running"], today:)
              sprint = ::Sprint.new(name: "Sprint #{row['number']}", project:, start_date: start, finish_date: finish,
                                    status: sprint_status(row["number"], team["running"]))
              sprint.save!(validate: false)
              ::SprintGoal.create!(sprint:, project:, text: row["goal"]) if row["goal"]
              ::Planniq::SprintNote.create!(sprint:, capacity: team["capacity"], goal_met: row["goal_met"], retro_action: row["retro"])
              running = sprint if sprint.active?
              (row["done"] || []).each { |item| sprint_item(project, sprint, item.merge("status" => "Closed"), closed_on: finish - 1) }
              (row["open"] || []).each { |item| sprint_item(project, sprint, item.merge("status" => "New")) }
              (row["items"] || []).each do |item|
                sprint_item(project, sprint, item, closed_on: item["closed_day"] && sprint_working_day(start, item["closed_day"]))
              end
            end
            team["backlog"].each_with_index do |item, index|
              wp = sprint_item(project, nil, item)
              wp.update_column(:position, index + 1)
              wp.custom_field_values = { ready.id => item["ready"] ? "1" : "0" } if ready
              wp.save!(validate: false) if ready
            end
            log_hours(project, running, team["members"]) if running
            report << "sprints of #{project.name}: #{team['sprints'].length} with their items"
          end
        end

        # OpSprints plans five sprints ahead: what a running demo misses is added, with the load the board shows.
        PLANNED_SPRINTS = {
          "Team Lyon" => [[23, "Phase 3 site list and folder sharing", 14], [24, "Link the mail archive from work items", 10], [25, "Hardening, PI objectives met", 6]],
          "Team Core" => [[23, "WIP limits on boards", 20], [24, "Quick filters for boards", 18], [25, "Burndown chart in Backlogs", 12]]
        }.freeze

        def seed_planned_sprints(report, today: Date.today)
          PLANNED_SPRINTS.each do |name, rows|
            project = ::Project.find_by(name:) || next
            rows.each do |number, goal, points|
              next if ::Sprint.exists?(project:, name: "Sprint #{number}")

              start, finish = sprint_dates(number, running: 21, today:)
              sprint = ::Sprint.new(name: "Sprint #{number}", project:, start_date: start, finish_date: finish, status: "in_planning")
              sprint.save!(validate: false)
              ::SprintGoal.create!(sprint:, project:, text: goal)
              ::Planniq::SprintNote.create!(sprint:, capacity: 24)
              sprint_item(project, sprint, { "subject" => goal, "type" => "User story", "status" => "New", "points" => points })
              report << "#{name}: #{sprint.name}"
            end
          end
        end

        # The program increments of the twin's trains (db/demo/pi.yml, change trains-and-pi): increments, team
        # sprints, features in the sprint that holds their due date, milestones, PI objectives with business value,
        # risks with their ROAM state, confidence votes and sprint changes. A train with an increment is left alone.
        def seed_pi(report)
          settings = PiPages.seed!
          YAML.safe_load_file(File.join(ROOT, "pi.yml"))["trains"].each do |train|
            project = ::Project.find_by(identifier: identifier(train["project"]))
            next report << "PI skipped for #{train['project']}: no such project" unless project
            next report << "PI of #{project.name}: kept" if ::Planniq::ProgramIncrement.exists?(project:)

            pis = train["increments"].map do |i|
              ::Planniq::ProgramIncrement.create!(project:, name: i["name"], start_date: Date.parse(i["start"]), iterations: i["iterations"],
                                                  weeks: i["weeks"], ip_weeks: i["ip_weeks"])
            end
            (train["sprints"] || []).each { |row| pi_sprint(row) }
            made = {}
            (train["features"] || []).each { |row| (wp = pi_feature(row)) && made[row["subject"]] = wp }
            (train["features"] || []).each do |row|
              next unless row["after"] && made[row["subject"]] && made[row["after"]]

              ::Relation.new(from: made[row["subject"]], to: made[row["after"]], relation_type: "follows").save!(validate: false)
            end
            (train["milestones"] || []).each do |row|
              target = ::Project.find_by(identifier: identifier(row["project"])) || next
              due = Date.parse(row["due"])
              sprint_item(target, nil, { "subject" => row["subject"], "type" => "Milestone", "status" => "Scheduled" })
                .update_columns(start_date: due, due_date: due, schedule_manually: true)
            end
            (train["objectives"] || []).each do |row|
              team = ::Project.find_by(identifier: identifier(row["team"])) || next
              wp = sprint_item(team, nil, { "subject" => row["subject"], "type" => PiPages::OBJECTIVE, "status" => "In development" })
              wp.custom_field_values = { settings["bv_field"] => row["bv"].to_s, settings["actual_bv_field"] => row["actual"].to_s,
                                         settings["committed_field"] => row["committed"] ? "1" : "0" }.compact
              wp.save!(validate: false)
            end
            roam = ::WorkPackageCustomField.find(settings["roam_field"])
            (train["risks"] || []).each do |row|
              target = ::Project.find_by(identifier: identifier(row["project"])) || next
              wp = sprint_item(target, nil, { "subject" => row["subject"], "type" => "Risk", "status" => "In development" })
              wp.custom_field_values = { roam.id => roam.custom_options.find_by(value: row["roam"])&.id.to_s }
              wp.save!(validate: false)
            end
            (train["votes"] || []).each do |row|
              user = person(row["name"]) || next
              ::Planniq::ConfidenceVote.create!(program_increment: pis.first, user:, vote: row["vote"])
            end
            (train["changes"] || []).each do |row|
              team = ::Project.find_by(identifier: identifier(row["team"])) || next
              sprint = ::Sprint.find_by(project: team, name: row["sprint"]) || next
              item = sprint_item(project, nil, { "subject" => "#{row['kind'].capitalize} #{sprint.name} of #{team.name}", "type" => "Sprint change", "status" => "Waiting" })
              ::Planniq::SprintChange.create!(program_increment: pis.first, sprint:, work_package: item, kind: row["kind"], days: row["days"],
                                              reason: row["reason"], requested_by: person(row["by"]))
            end
            report << "PI of #{project.name}: #{pis.map(&:name).join(', ')} with #{made.size} features"
          end
        end

        # The value stream of each train, from the label its note names (change value-streams). A train with a label
        # keeps it. Needs Rails.
        def label_streams(report)
          settings = ValueStreams.seed!
          field = ::ProjectCustomField.find(settings["stream_field"])
          options = field.custom_options.pluck(:value, :id).to_h
          made = 0
          ::Project.where.not(status_explanation: [nil, ""]).find_each do |project|
            label = ValueStreams.from_note(project.status_explanation)
            next if label.nil? || ValueStreams.project_values([project.id], settings)[project.id]

            option = options[label] || field.custom_options.create!(value: label, position: options.size + 1).id
            ::CustomValue.create!(customized: project, custom_field_id: field.id, value: option.to_s)
            made += 1
          end
          # The trains of Digital Schleswig-Holstein whose note names no label (OpPortfolioPage, 8 November 2026).
          { "Citizen ART" => "Citizen services", "Grid ART" => "Grid and infrastructure", "Identity ART" => "Digital workplace" }.each do |name, label|
            project = ::Project.find_by(name:)
            next if project.nil? || ValueStreams.project_values([project.id], settings)[project.id]

            option = options[label] || field.custom_options.create!(value: label, position: options.size + 1).id
            options[label] = option
            ::CustomValue.create!(customized: project, custom_field_id: field.id, value: option.to_s)
            made += 1
          end
          # A value stream opens in its portfolio, under the portfolio's menu: the portfolio needs the modules its
          # views stand for (ADR 0039).
          portfolios = ::Project.where.not(status_explanation: [nil, ""]).to_a.select { |p| ValueStreams.from_note(p.status_explanation) }
                                .filter_map { |p| p.ancestors.find { |a| a.workspace_type.to_s == "portfolio" } }.uniq
          portfolios.each { |portfolio| portfolio.enabled_module_names = portfolio.enabled_module_names | ValueStreams::PORTFOLIO_MODULES }
          report << "value streams: #{made} trains labelled, #{portfolios.length} portfolios with their views"
        end

        # The strategic goals of the twin (db/demo/goals.yml, change goals): each goal in its portfolio's project with
        # owner and horizon, its key results with their measure, the projects and value streams that move it, and
        # the latest check-in. A goal that exists is completed, nothing is changed that is set. Needs Rails.
        def seed_goals(report)
          settings = GoalsPage.seed!
          streams = defined?(ValueStreams) ? ValueStreams.project_values(::Project.ids) : {}
          made = 0
          YAML.safe_load_file(File.join(ROOT, "goals.yml"))["goals"].each do |row|
            portfolio = ::Project.find_by(identifier: identifier(row["portfolio"])) || next
            portfolio.enabled_module_names = portfolio.enabled_module_names | ["work_package_tracking"]
            goal = portfolio.work_packages.joins(:type).find_by(subject: row["subject"], types: { name: Goals::GOAL }) ||
                   sprint_item(portfolio, nil, { "subject" => row["subject"], "type" => Goals::GOAL, "status" => "In development", "assignee" => row["owner"] })
            goal.update_columns(start_date: Date.parse(row["horizon"].first), due_date: Date.parse(row["horizon"].last))
            row["results"].each do |kr_row|
              kr = ::WorkPackage.joins(:type).find_by(subject: kr_row["subject"], types: { name: Goals::KEY_RESULT }) ||
                   sprint_item(portfolio, nil, { "subject" => kr_row["subject"], "type" => Goals::KEY_RESULT, "status" => "In development", "assignee" => row["owner"] })
              kr.update_columns(parent_id: goal.id) if kr.parent_id != goal.id
              values = { settings["kr_start_field"] => kr_row["start"], settings["kr_current_field"] => kr_row["current"],
                         settings["kr_target_field"] => kr_row["target"], settings["kr_unit_field"] => kr_row["unit"] }
              values.each do |field, value|
                next if value.nil? || ::CustomValue.exists?(customized: kr, custom_field_id: field)

                ::CustomValue.create!(customized: kr, custom_field_id: field, value: value.to_s)
              end
            end
            (row["links"] || []).each do |name|
              projects = [::Project.find_by(identifier: identifier(name))].compact
              projects = ::Project.where(id: streams.select { |_, label| label == name }.keys).to_a if projects.empty?
              projects.each { |p| ::Planniq::GoalLink.find_or_create_by!(work_package: goal, project: p) }
            end
            ::Planniq::GoalLink.find_or_create_by!(work_package: goal, project: portfolio) { |l| l.role = "leads" }
            if (ci = row["check_in"]) && !::Planniq::CheckIn.exists?(work_package: goal)
              ::Planniq::CheckIn.create!(work_package: goal, user: person(ci["by"]), date: Date.parse(ci["date"]), status: row["status"], text: ci["text"])
            end
            made += 1
          end
          report << "goals: #{made} with their key results"
        end

        # The budgets of the twin's projects and the portfolios' lean budgets (db/demo/finances.yml, change
        # money-and-time): an OpenProject budget per project, its spent as hours on its work at planniq's rate, its
        # remaining work, and the lean budgets with their guardrails and train shares. A project with a budget keeps
        # it. Needs Rails.
        def seed_finances(report)
          data = YAML.safe_load_file(File.join(ROOT, "finances.yml"))
          activity = ::TimeEntryActivity.where(active: true).order(:position).first || ::TimeEntryActivity.first
          made = 0
          data["budgets"].each do |row|
            project = ::Project.find_by(identifier: identifier(row["project"])) || next
            next if ::Budget.exists?(project:)

            project.enabled_module_names = project.enabled_module_names | %w[budgets costs time_tracking work_package_tracking]
            lead = ::User.find_by(id: Attributes.lead_id(project)) || ::User.admin.first
            ::Budget.create!(project:, subject: "Budget #{project.name}", description: "", author: lead, fixed_date: Date.new(Date.today.year, 1, 1), base_amount: row["budget"])
            work = sprint_item(project, nil, { "subject" => "Work of #{project.name}, remaining", "type" => "Task", "status" => "In development" })
            work.update_columns(estimated_hours: row["remaining"], remaining_hours: row["remaining"])
            hours = (row["spent"].to_f / Money::DEFAULT_RATE).round(1)
            ::TimeEntry.new(project:, user: lead, logged_by: lead, entity: work, activity:, hours:, spent_on: Date.today - 7).save!(validate: false)
            made += 1
          end
          data["lean"].each do |row|
            portfolio = ::Project.find_by(identifier: identifier(row["portfolio"])) || next
            lb = ::Planniq::LeanBudget.find_or_create_by!(project: portfolio, year: row["year"]) { |b| b.amount = row["amount"] }
            # A guardrail per train (ADR 0014): an older one named after a value stream takes its train's name.
            renamed = { "Digital workplace" => "Workplace solution train", "Citizen services" => "Citizen ART", "Grid and infrastructure" => "Grid ART",
                        "Corporate services" => "Corporate services ART", "Customs for traders" => "Customs ART", "Health data for citizens" => "Health data ART" }
            lb.guardrails.where(label: renamed.keys).each { |g| g.update!(label: renamed[g.label]) unless lb.guardrails.exists?(label: renamed[g.label]) }
            row["guardrails"].each { |label, amount| lb.guardrails.find_or_create_by!(label:) { |g| g.amount = amount } }
            row["shares"].each do |name, percent|
              train = ::Project.find_by(identifier: identifier(name)) || next
              lb.train_shares.find_or_create_by!(project: train) { |s| s.percent = percent }
            end
          end
          report << "finances: #{made} budgets, #{data['lean'].length} lean budgets"
        end

        # People's availability, time off and allocations, and open roles (db/demo/resources.yml, change resources). A
        # person with allocations keeps them. Needs Rails.
        def seed_resources(report, today: Date.today)
          data = YAML.safe_load_file(File.join(ROOT, "resources.yml"))
          monday = Resources.monday(today)
          made = 0
          data["people"].each do |row|
            user = person(row["name"]) || next
            next if ::Planniq::Allocation.exists?(principal: user)

            ::Planniq::Availability.for(user).update!(contract_hours: row["contract"], preferred_hours: row["preferred"], max_on_one: row["max_on_one"],
                                                      note: row["note"])
            (row["time_off"] || []).each do |from, to, note|
              ::Planniq::TimeOff.create!(user:, from_date: monday + from, to_date: monday + to, note:)
            end
            row["allocations"].each do |name, hours|
              project = ::Project.find_by(identifier: identifier(name)) || next
              ::Planniq::Allocation.create!(principal: user, project:, hours:)
              made += 1
            end
          end
          (data["roles"] || []).each do |row|
            project = ::Project.find_by(identifier: identifier(row["project"])) || next
            next unless defined?(::PlaceholderUser)

            role = ::PlaceholderUser.find_by(lastname: row["name"]) || ::PlaceholderUser.create!(name: row["name"])
            ::Planniq::Allocation.find_or_create_by!(principal: role, project:) { |a| a.hours = row["hours"]; a.role = row["name"] }
          end
          report << "resources: #{made} allocations"
        end

        # The decisions with their chains, intake requests with WSJF, and the logs of the twin (db/demo/decisions.yml,
        # change decisions-intake). A work item that exists by subject is kept. Needs Rails.
        # The service desk of the twin (db/demo/service_desk.yml): its requests with their SLA, the work items that
        # solve some, and a change waiting for approval.
        def seed_desk(report, now: Time.current)
          project = DeskPage.seed!
          rows = YAML.safe_load_file(File.join(ROOT, "service_desk.yml"))["requests"]
          made = 0
          rows.each do |row|
            next if ::WorkPackage.exists?(project:, subject: row["subject"])

            wp = make_work_item(project, { "subject" => row["subject"], "type" => Desk::KINDS[row["kind"]][:type], "status" => row["status"],
                                           "assignee" => row["assignee"], "priority" => row["priority"] }, {})
            solver = row["solved_in"] && (::Project.find_by(identifier: identifier(row["solved_in"]["project"])) || nil)
            solver &&= ::WorkPackage.find_by(project: solver, subject: row["solved_in"]["subject"]) ||
                       make_work_item(solver, { "subject" => row["solved_in"]["subject"], "type" => "Task", "status" => "In progress",
                                                "assignee" => row["assignee"] }, {})
            ::Planniq::DeskRequest.create!(work_package: wp, requester_name: row["requester"], channel: row["channel"], votes: row["votes"].to_i,
                                           due_at: Desk.due_from_left(now.utc, row["left"].to_f), solved_by: solver)
            DecidePages.chain!(wp, [::User.find_by(login: "admin") || ::User.admin.first]) if row["approval"]
            made += 1
          end
          report << "Service desk: #{made} requests"
        end

        # Delivery of the twin (db/demo/delivery.yml): deploys and test cases with a manual run.
        def seed_delivery(report)
          data = YAML.safe_load_file(File.join(ROOT, "delivery.yml"))
          project = ::Project.find_by(identifier: identifier(data["project"])) || (return report << "Delivery: no #{data['project']}")
          return report << "Delivery: kept" if ::Planniq::TestCase.exists?(project:)

          data["deploys"].each { |d| ::Planniq::Deploy.create!(project:, version: d["version"], environment: d["environment"], state: "done") }
          cases = data["cases"].to_h { |c| [c["title"], ::Planniq::TestCase.create!(project:, suite: c["suite"], title: c["title"])] }
          run = ::Planniq::TestRun.create!(project:, name: data["run"]["name"], source: "manual", user: ::User.find_by(login: "admin"))
          data["run"]["results"].each { |title, state| ::Planniq::TestResult.create!(run:, test_case: cases.fetch(title), state:) }
          report << "Delivery: #{data['deploys'].length} deploys, #{cases.length} test cases"
        end

        # OpDelivery's rows: project, repository, open pull requests, next release with days ahead, version in production
        # with the days between deploys, tests passed, failed and run; what neither passed nor failed is blocked.
        SHIPPING = [
          ["Team Core", "openproject-core", 5, "Release 16.6", 14, "16.4.2", 14, 5, 1, 6],
          ["OpenProject core", "openproject-core", 5, "Release 16.6", 14, "16.4.2", 14, 5, 1, 6],
          ["Team Lyon", "northwind-rollout-lyon", 1, "Phase 3 rollout", 21, "lyon-1.0", 3, 16, 0, 17],
          ["Northwind rollout Lyon", "northwind-rollout-lyon", 1, "Phase 3 rollout", 21, "lyon-1.0", 3, 16, 0, 17],
          ["Citizen ART", "citizen-portal", 3, "Citizen portal 4.2", 7, "4.1.3", 7, 5, 1, 7]
        ].freeze

        # OpPackages: real packages in Forgejo's registry, with what the pipelines said about them.
        CORE = "schleswig-holstein/openproject-core"
        LYON = "schleswig-holstein/northwind-rollout-lyon"
        PACKAGES = [
          [CORE, "container", "openproject-core", "16.4.1", "Run #388", "4be2c71 on release-16.4", "16.4.1", 0],
          ["schleswig-holstein/northwind-rollout-lyon", "generic", "lyon-config", "lyon-1.0", "Run #352", "c09d4a2 on main", "Phase 1 go-live", 0],
          [CORE, "container", "openproject-core", "16.4.2", "Run #401", "9a11f02 on release-16.4", "16.4.2", 0],
          [CORE, "helm", "openproject-helm", "16.4.2", "Run #401", "9a11f02 on release-16.4", "16.4.2", 0],
          [LYON, "generic", "lyon-config", "lyon-2.0-rc1", "Run #398", "e2f6d58 on lyon-phase-2", "Phase 2 go-live", 0],
          [CORE, "helm", "openproject-helm", "16.5.0-rc1", "Run #412", "0c7a3d9 on release-16.5", "Release 16.5", 0],
          [CORE, "container", "openproject-core", "16.5.0-rc1", "Run #412", "0c7a3d9 on release-16.5", "Release 16.5", 1]
        ].freeze
        INSIDE = { "components" => 412, "licences" => [["MIT", 58], ["Apache-2.0", 24], ["BSD", 10], ["LGPL", 5], ["Other, approved", 3]],
                   "findings" => [["High", "Image library in the PDF export, heap overflow on crafted files", "Fix is an update in 16.5.0-rc2"],
                                  ["Medium", "Outdated base image layer", "Rebuilt on the next release candidate"],
                                  ["Fixed", "Token logged in debug mode", "Fixed in 16.4.2"]] }.freeze
        PACKAGE_DEPLOYS = [["OpenProject core", "16.5.0-rc1", "test"], ["OpenProject core", "16.4.2", "acceptance"],
                           ["Northwind rollout Lyon", "lyon-2.0-rc1", "acceptance"]].freeze

        def seed_packages(report)
          return report << "Packages: Forgejo is not linked" unless DeliveryPages::Forge.new.linked?

          PACKAGES.each do |repo, type, name, version, run, commit, release, alerts|
            PackageSeed.new(repo.split("/").first).publish(type, name, version)
            DeliveryPages.report_package!(repo:, package: name, version:, run:, commit_ref: commit, release:, alerts:,
                                          inside: version == "16.5.0-rc1" && type == "container" ? INSIDE : nil)
          end
          PACKAGE_DEPLOYS.each do |name, version, environment|
            project = ::Project.find_by(name:) or next
            ::Planniq::Deploy.find_or_create_by!(project:, version:, environment:) { |d| d.state = "done" }
          end
          report << "Packages: #{PACKAGES.length} versions"
        end

        def seed_shipping(report)
          return report << "Delivery: Forgejo is not linked" unless DeliveryPages::Forge.new.linked?

          SHIPPING.each do |name, repository, pulls, release, ahead, version, every, passed, failed, ran|
            project = ::Project.find_by(name:) || next
            full = DeliveryPages.seed_repo(repository, name, pulls, failing: failed.positive?) || next
            DeliveryPages.link_repo!(project, full)
            ::Version.find_or_create_by!(project:, name: release) { |v| v.effective_date = Date.today + ahead }
            next if ::Planniq::Deploy.exists?(project:, version:)

            4.times do |i|
              deploy = ::Planniq::Deploy.create!(project:, version: i.zero? ? version : "#{version}-#{i}", environment: "production", state: "done")
              at = (Date.today - (i * every) - 1).to_time
              deploy.update_columns(created_at: at, updated_at: at)
            end
            run = ::Planniq::TestRun.create!(project:, name: "#{version}, pipeline", source: "pipeline")
            ran.times do |i|
              test_case = ::Planniq::TestCase.find_or_create_by!(project:, suite: "Pipeline", title: "Check #{i + 1}")
              ::Planniq::TestResult.create!(run:, test_case:, state: i < passed ? "passed" : (i < passed + failed ? "failed" : "blocked"))
            end
          end
          report << "Delivery: #{SHIPPING.length} shipping"
        end

        # The twin's people have worked here for a while: only a person the twin draws as new (OpOnboarding) gets the
        # welcome and the checklist, so their accounts are a year old. Olivia Brandt is the person OpHome draws, so her
        # Home starts with OpHome's widgets, not the product owner's. A layout she changed herself is left alone. Needs Rails.
        def seed_people(report)
          people = ::User.where("mail LIKE ?", "%@example.org").where.not("login LIKE ?", "thematiq-e2e%")
                         .where("created_at > ?", Date.today - Onboarding::NEW_DAYS)
          count = people.update_all(created_at: Date.today - 365)
          report << "People: #{count} made older than #{Onboarding::NEW_DAYS} days" if count.positive?
          olivia = ::User.find_by(login: "olivia.brandt")
          return unless olivia && !::Planniq::HomeLayout.exists?(user_id: olivia.id)

          ::Planniq::HomeLayout.create!(user_id: olivia.id, layout: Home.default_layout(:member), simple: false)
          report << "Home: #{olivia.name} starts with OpHome's widgets"
        end

        # The job titles of OpPeople, in OpenProject's job title attribute (a user attribute marked job_title): People shows them in its table and the
        # top bar under the name (OpHeader). A title someone set already is left alone.
        JOB_TITLES = {
          "Olivia Brandt" => "Delivery lead", "Tom Achterberg" => "Senior developer", "Priya Raman" => "Developer",
          "Lars Jensen" => "System architect", "Jana Köhler" => "GIS engineer", "Henrik Vogel" => "UX designer",
          "Bernd Krüger" => "Program manager", "Petra Lange" => "Project manager",
          "Anke Petersen" => "Head of digital workplace", "Jens Hansen" => "Head of citizen services",
          "Maren Clausen" => "Head of infrastructure", "Sven Möller" => "Data centre operator",
          "Marc Dubois" => "Project owner, Ville de Lyon", "Hauke Jessen" => "Product manager",
          "Jonas Weber" => "Release train engineer", "Nina Vogt" => "Agile coach"
        }.freeze

        # The colours of OpAllWorkItems for each type and status, which OpenProject keeps on them and planniq shows.
        # Only where a type or status has no colour yet: an administrator's choice stays.
        TYPE_COLOURS = {
          "Goal" => "#6B3FA0", "Key result" => "#8A63C4", "Request" => "#7A6A58", "Epic" => "#005B77",
          "Capability" => "#2B4C7E", "Feature" => "#538B28", "Bug" => "#AB0000", "Task" => "#08A5DF",
          "Milestone" => "#2F9E44", "User story" => "#1A67A3", "Deliverable" => "#C98A12", "Impediment" => "#D9480F",
          "Retro action" => "#4A3F8F", "Service request" => "#0082C9", "Risk" => "#E8A33D",
          "Decision" => "#3D4047", "Issue" => "#C64E0B", "Change request" => "#6B5FC7"
        }.freeze
        STATUS_COLOURS = {
          "New" => "#7BF4CC", "In development" => "#21C8DE", "In progress" => "#21C8DE", "In review" => "#8FF09C",
          "On hold" => "#FF9D2E", "Waiting" => "#FF9D2E", "Needs clarification" => "#F977A6",
          "Ready for decision" => "#8A63C4"
        }.freeze

        def seed_colours(report)
          count = [[::Type, TYPE_COLOURS], [::Status, STATUS_COLOURS]].sum do |model, colours|
            model.where(color_id: nil, name: colours.keys).sum do |record|
              hex = colours.fetch(record.name)
              colour = ::Color.find_by(hexcode: hex) || ::Color.create!(name: "#{record.name} (#{hex})", hexcode: hex)
              record.update_column(:color_id, colour.id)
              1
            end
          end
          # OpenProject's New and Closed are dark and grey; the reports stack them as the boards do.
          { "New" => "#C3FAE8", "Closed" => "#2F9E44" }.each do |name, hex|
            colour = ::Color.find_by(hexcode: hex) || ::Color.create!(name: "#{name} (#{hex})", hexcode: hex)
            ::Status.where(name:).update_all(color_id: colour.id)
          end
          report << "Colours: #{count} types and statuses" if count.positive?
        end

        # OpenProject's own sample projects are not in the twin: their statuses, news and work would show beside the
        # twin's on Boards, Projects and Home. Archived, not deleted, so an administrator can bring them back.
        SAMPLE_PROJECTS = %w[demo-project your-scrum-project].freeze

        def archive_samples(report)
          samples = ::Project.where(identifier: SAMPLE_PROJECTS, active: true)
          names = samples.map(&:name)
          samples.update_all(active: false)
          report << "Archived OpenProject's sample projects: #{names.join(', ')}" if names.any?
        end

        # What the twin's Olivia sees: she is a member of the portfolios on OpProjects, not only of her own projects, and
        # the Workplace ART hangs under the Workplace solution train. Team Lyon and Team Core carry cards with a person
        # and a date, and every status on a board is one of the twin's five. Only what is missing is filled in, so a
        # later run leaves changes alone.
        OLIVIA_PROJECTS = %w[service-desk citizen-art grid-art identity-art digital-schleswig-holstein workplace-solution-train workplace-art team-core data-centre-move-kiel
                             server-migration-kiel network-migration records-archive-migration scanning-and-indexing
                             archive-system-tender product openproject-core gantt-export-rewrite internal].freeze
        CARD_PROJECTS = %w[team-lyon team-core workplace-art northwind-rollout-lyon].freeze
        CARD_TYPES = ["User story", "Feature", "Task", "Bug", "Epic", "PI objective", "Risk", "Enabler"].freeze
        LEFTOVER_PORTFOLIO = "digital-sh"
        DESCRIPTIONS = {
          "northwind-rollout-lyon" => "Rollout of OpenProject with Nextcloud project folders for Ville de Lyon, phase 2. Go-live on Monday 2 November 2026.",
          "records-archive-migration" => "Move 40 years of paper and digital records into one archive system. A PM² project in four phases, " \
                                         "with a steering committee deciding at each gate. Two subprojects carry the work: one in PM², one as a waterfall tender.",
          "data-centre-move-kiel" => "Move the state's servers and networks out of the old rooms into the new data centre in Kiel, and close the " \
                                     "old rooms by June 2027. A program is a project with projects below it: it owns the benefits and the shared " \
                                     "budget, each project delivers its part.",
          "team-lyon" => "Product owner Olivia Brandt. The team delivers the PM²-Agile project Northwind rollout Lyon and features of epic E-19 " \
                         "for the Workplace ART. It stays together after the rollout ends.",
          "team-core" => "Product owner Hauke Jessen. The team builds the OpenProject product, epics E-19 and E-12, for the Workplace ART. " \
                         "It stays together from release to release.",
          "workplace-art" => "A long-lived team of agile teams that serves the value stream Digital workplace, one of the two trains of the " \
                             "Workplace solution train under the portfolio. The teams plan together every program increment and deliver on " \
                             "one cadence. A train has no project, no finish date and no budget of its own."
        }.freeze

        def seed_olivia(report, today: Date.today)
          olivia = ::User.find_by(login: "olivia.brandt")
          return unless olivia

          # The twin writes dates as 2 Nov 2026 and times on the 24-hour clock.
          Setting.date_format = "%-d %b %Y"
          Setting.time_format = "%H:%M"
          # The name in the top bar, as the twin shows it.
          settings = Setting.plugin_openproject_thematiq if Setting.respond_to?(:plugin_openproject_thematiq)
          Setting.plugin_openproject_thematiq = settings.to_h.merge("organisation" => "Schleswig-Holstein") if settings.respond_to?(:to_h)

          # OpNav's menu for everyone who leads or works in a project: Team planner, Budgets and Activity are in it.
          ::Role.givable.where(name: ["Member", "Project manager", "Product owner", "Program manager", "Release train engineer",
                                      "Solution train engineer", "Portfolio owner"]).each do |given|
            %i[view_project_activity view_calendar view_team_planner view_budgets add_subprojects].each { |p| given.add_permission!(p) unless given.permissions.include?(p) }
          end
          ::Role.givable.where(name: "Product owner").each { |given| given.add_permission!(:create_sprints) unless given.permissions.include?(:create_sprints) }
          # Olivia runs the instance as OpAdmin shows her: she is an administrator.
          olivia.update!(admin: true) unless olivia.admin?
          # Olivia may invite a person, as on OpPeople.
          staff = ::GlobalRole.find_by(name: "Staff and projects manager")
          if staff
            staff.add_permission!(:create_user) unless staff.permissions.include?(:create_user)
            ::Member.new(principal: olivia, project: nil, roles: [staff]).save! unless ::Member.exists?(principal: olivia, project: nil)
          end
          seed_planned_sprints(report)
          ::Project.active.where.not(identifier: SAMPLE_PROJECTS).find_each do |p|
            # Every project menu has Documents (11 November 2026, ADR 0039).
            wanted = p.enabled_module_names | %w[activity backlogs board_view budgets calendar_view costs documents gantt meetings team_planner_view time_tracking wiki]
            p.enabled_module_names = wanted unless (wanted - p.enabled_module_names).empty?
          end
          DESCRIPTIONS.each do |identifier, text|
            project = ::Project.find_by(identifier:)
            project.update_columns(description: text) if project && project.description.blank?
          end
          role = ::Role.givable.find_by(name: "Member")
          joined = ::Project.where(identifier: OLIVIA_PROJECTS).reject { |p| ::Member.exists?(project: p, principal: olivia) }
          joined.each { |p| add_member(p, olivia, role) }
          report << "Olivia joined #{joined.length} projects" if joined.any?
          place_workplace_art(report)
          fill_cards(report, today)
        end

        def place_workplace_art(report)
          art = ::Project.find_by(identifier: "workplace-art")
          train = ::Project.find_by(identifier: "workplace-solution-train")
          if art && train && art.parent_id != train.id
            art.parent = train
            art.save!(validate: false)
            report << "Workplace ART moved under the Workplace solution train"
          end
          leftover = ::Project.find_by(identifier: LEFTOVER_PORTFOLIO)
          return unless leftover&.active?

          ::Project.where(id: leftover.self_and_descendants.select(:id)).update_all(active: false)
          report << "Archived the leftover portfolio #{leftover.name}"
        end

        def fill_cards(report, today)
          development = ::Status.find_by(name: "In development")
          open = ::WorkPackage.joins(:status, :project, :type).where(statuses: { is_closed: false }, projects: { identifier: CARD_PROJECTS },
                                                                     types: { name: CARD_TYPES })
          moved = ::WorkPackage.joins(:status, :project).where(statuses: { name: ["Scheduled", "In progress"] },
                                                               projects: { identifier: OLIVIA_PROJECTS + CARD_PROJECTS }).pluck(:id)
          ::WorkPackage.where(id: moved).update_all(status_id: development.id) if development
          filled = 0
          open.includes(:project).order(:id).each do |wp|
            people = wp.project.users.where("users.mail LIKE ?", "%@example.org").order(:id).to_a
            changes = {}
            changes[:assigned_to_id] = people[wp.id % people.length].id if wp.assigned_to_id.nil? && people.any?
            changes[:due_date] = today + ((wp.id % 28) - 4).days if wp.due_date.nil?
            next if changes.empty?

            wp.update_columns(changes)
            filled += 1
          end
          report << "Cards: #{filled} filled in, #{moved.length} in the twin's statuses" if filled.positive? || moved.any?
        end

        # Olivia's inbox as OpNotifications draws it: what others did on her work, unread. Only when her inbox is empty.
        NOTIFICATIONS = [["Tom Achterberg", "Single sign-on through Keycloak", :mentioned],
                         ["Priya Raman", "Folder link breaks on rename", :assigned],
                         ["Tom Achterberg", "Keycloak realm for Lyon arrives late", :watched],
                         ["Jana Köhler", "Go-live clashes with the city's holidays", :mentioned]].freeze

        def seed_notifications(report)
          olivia = ::User.find_by(login: "olivia.brandt")
          return if olivia.nil? || ::Notification.exists?(recipient_id: olivia.id)

          made = NOTIFICATIONS.count do |name, subject, reason|
            wp = ::WorkPackage.find_by(subject:)
            actor = person(name)
            next false unless wp && actor && wp.last_journal

            ::Notification.create!(recipient: olivia, actor:, resource: wp, journal: wp.last_journal, reason:, read_ian: false)
          end
          report << "Notifications: #{made} for Olivia" if made.positive?
        end

        # OpNotifications: comments behind the mentions, a status change, a date alert, and two read ones of earlier.
        NOTES = [["Tom Achterberg", "Single sign-on through Keycloak", "@Olivia the folder link now survives a rename of the project. Can you check it against the Lyon plan before Thursday?", 0],
                 ["Jana Köhler", "Go-live clashes with the city's holidays", "@Olivia the city's holidays fall in the go-live week. Can we move the cut-over by a week?", 3]].freeze

        def seed_notification_details(report)
          olivia = ::User.find_by(login: "olivia.brandt") or return report
          now = Time.current.change(hour: 9, min: 12)
          NOTES.each do |name, subject, note, days|
            wp = ::WorkPackage.find_by(subject:) or next
            actor = person(name) or next
            # The text goes on the journal that is there: a new journal would make core work out its notifications
            # again, and a mention written as plain text would lose this one.
            journal = wp.last_journal
            journal.update_columns(notes: note, user_id: actor.id)
            notification = ::Notification.find_or_create_by!(recipient: olivia, resource: wp, reason: :mentioned) do |n|
              n.actor = actor
              n.journal = journal
              n.read_ian = false
            end
            notification.update_columns(actor_id: actor.id, journal_id: journal.id, created_at: now - days.days, read_ian: days.positive?)
          end
          folder = ::WorkPackage.find_by(subject: "Folder link breaks on rename")
          if folder && !::Notification.exists?(recipient: olivia, resource: folder, reason: :date_alert_due_date)
            folder.update_columns(due_date: Date.current + 2)
            ::Notification.create!(recipient: olivia, resource: folder, journal: folder.last_journal, reason: :date_alert_due_date, read_ian: false,
                                   created_at: now.change(hour: 7, min: 0))
          end
          ::Notification.where(recipient: olivia, reason: :assigned).update_all(created_at: now.change(hour: 8, min: 5))
          report
        end

        # Eight weeks of status history for the flow reports: seeded work is made in one go, so cumulative flow, created
        # against resolved and cycle time would stay empty. A work item with only its first journal gets the steps to the
        # status it has now, spread over the weeks before the seed. Real journals, so the reports read them as any other.
        HISTORY_PROJECTS = %w[workplace-art team-lyon team-core northwind-rollout-lyon netzausbau-nord].freeze

        def seed_history(report, today: Date.today)
          ids = ::Status.pluck(:name, :id).to_h
          made = 0
          # The sprints of a stage have their own closing days; the stage burndown reads those.
          staged = ::Sprint.where(project_id: ::Planniq::Stage.select(:project_id)).ids
          ::WorkPackage.joins(:project).where(projects: { identifier: HISTORY_PROJECTS }).includes(:status).find_each do |wp|
            journals = ::Journal.where(journable_type: "WorkPackage", journable_id: wp.id).to_a
            next unless journals.one?
            next if staged.include?(wp.sprint_id)

            steps = history_steps(wp.status)
            dates = history_dates(wp.id, steps.length, today)
            ::WorkPackage.transaction { write_history(wp, journals.first, steps.map { |s| ids.fetch(s) }, dates) }
            made += 1
          end
          report << "History: #{made} work items" if made.positive?
        end

        def history_steps(status)
          return ["New"] if status.name == "New"
          return ["New", "In development", status.name].uniq unless status.is_closed || status.name == "In development"

          status.is_closed ? ["New", "In development", "In review", status.name] : ["New", status.name]
        end

        def history_dates(id, count, today)
          random = Random.new(id)
          day = today - random.rand(21..55)
          Array.new(count) do |i|
            day = [day + random.rand(3..9), today - 1].min if i.positive?
            day
          end
        end

        def write_history(wp, first, statuses, dates)
          stamps = dates.map { |d| d.to_time(:utc) + (12 * 3600) }
          period = ->(i) { [stamps[i], stamps[i + 1]] }
          data = first.data
          data.update_columns(status_id: statuses.first)
          ::Journal.where(id: first.id).update_all(["created_at = ?, updated_at = ?, validity_period = tstzrange(?, ?, '[)')", stamps.first, stamps.first, *period.call(0)])
          statuses.each_with_index.drop(1).each do |status, i|
            step = data.dup
            step.status_id = status
            step.save!(validate: false)
            journal = ::Journal.new(journable_type: "WorkPackage", journable_id: wp.id, user_id: wp.author_id, version: i + 1, notes: "",
                                    data_type: first.data_type, data_id: step.id, created_at: stamps[i], updated_at: stamps[i], validity_period: stamps[i]..)
            journal.save!(validate: false)
            ::Journal.where(id: journal.id).update_all(["validity_period = tstzrange(?, ?, '[)')", *period.call(i)])
          end
          wp.update_columns(created_at: stamps.first)
        end

        # The releases of Northwind rollout Lyon as OpGantt draws them, and its epics and features in them.
        RELEASES = [["Release 16.5", Date.new(2026, 10, 23), ["Release 16.5 scope", "Single sign-on through Keycloak"]],
                    ["Phase 2 rollout", Date.new(2026, 11, 2), ["Link Nextcloud project folders on rollout"]],
                    ["Release 16.6", nil, []]].freeze

        def seed_releases(report)
          project = ::Project.find_by(identifier: "northwind-rollout-lyon")
          return unless project

          finish = project.versions.find_by(name: "Finish")
          finish&.update_columns(name: "Phase 2 rollout")
          made = RELEASES.count do |name, date, subjects|
            version = project.versions.find_by(name:) || ::Version.create!(project:, name:, effective_date: date, status: "open")
            ::WorkPackage.where(project:, subject: subjects, version_id: nil).update_all(version_id: version.id)
            version.previously_new_record?
          end
          report << "Releases: #{made} made" if made.positive?
        end

        # The organisation of the twin's people, for Members. Everyone is of Northwind unless named here.
        ORGANISATIONS_OF = { "Marc Dubois" => "Ville de Lyon", "Jana Köhler" => "Stadtwerke Kassel" }.freeze

        def seed_organisations(report)
          field = ::UserCustomField.find_by(name: MembersPage::ORGANISATION) ||
                  ::UserCustomField.create!(name: MembersPage::ORGANISATION, field_format: "string",
                                            custom_field_section_id: ::UserCustomFieldSection.order(:position).first&.id)
          made = ::User.where("users.mail LIKE ?", "%@example.org").count do |user|
            value = ::CustomValue.find_or_initialize_by(customized_type: "Principal", customized_id: user.id, custom_field_id: field.id)
            next false if value.value.present?

            value.update!(value: ORGANISATIONS_OF.fetch(user.name, "Northwind Projects"))
          end
          report << "Organisations: #{made} people" if made.positive?
        end

        # Benefits, checklists, artefacts, dependencies and boards of the twin's projects.
        def seed_registers(report)
          made = 0
          YAML.safe_load_file(File.join(ROOT, "registers.yml")).each do |name, kinds|
            project = ::Project.find_by(identifier: identifier(name)) || next
            next if ::Planniq::RegisterItem.exists?(project:)

            kinds.each do |kind, rows|
              rows.each_with_index do |(item, detail, note, state), position|
                ::Planniq::RegisterItem.create!(project:, kind:, name: item, detail:, note:, state:, position:)
                made += 1
              end
            end
          end
          report << "Registers: #{made} lines" if made.positive?
        end

        def seed_job_titles(report)
          field = ::UserCustomField.find_by(semantic_key: "job_title") || ::UserCustomField.find_by(name: "Job title") ||
                  ::UserCustomField.create!(name: "Job title", field_format: "string", semantic_key: "job_title",
                                            custom_field_section_id: ::UserCustomFieldSection.order(:position).first&.id)
          count = 0
          ::User.where("mail LIKE ?", "%@example.org").find_each do |user|
            title = JOB_TITLES[user.name]
            next unless title

            value = ::CustomValue.find_or_initialize_by(customized_type: "Principal", customized_id: user.id,
                                                        custom_field_id: field.id)
            next if value.value.present?

            value.update!(value: title)
            count += 1
          end
          report << "Job titles: #{count} people" if count.positive?
        end

        # OpPeople's home teams and cost rates. A home team is a group; a rate stays when an administrator set one.
        HOMES = {
          "Olivia Brandt" => ["Delivery and projects", 95], "Tom Achterberg" => ["Platform", 90], "Priya Raman" => ["Platform", 85],
          "Lars Jensen" => ["Platform", 98], "Jana Köhler" => ["Field and data", 80], "Henrik Vogel" => ["Web and UX", 75],
          "Bernd Krüger" => ["Delivery and projects", 92], "Petra Lange" => ["Delivery and projects", 88],
          "Anke Petersen" => ["Management", 110], "Jens Hansen" => ["Management", 105], "Maren Clausen" => ["Management", 100],
          "Sven Möller" => ["External, Kieler Rechenzentrum", 120], "Marc Dubois" => ["External, customer", nil],
          "Hauke Jessen" => ["Delivery and projects", 95], "Jonas Weber" => ["Delivery and projects", 92], "Nina Vogt" => ["Platform", 80]
        }.freeze

        # OpHome is drawn on 12 October; on a later day Olivia's open tasks would all be overdue. They move with the day.
        BOARD_DAY = Date.new(2026, 10, 12)

        def seed_fresh_dates(report, today: Date.today)
          olivia = ::User.find_by(login: "olivia.brandt") || (return report)
          shift = (today - BOARD_DAY).to_i
          return report unless shift.positive?

          moved = ::WorkPackage.where(assigned_to: olivia).joins(:status, :type).where(statuses: { is_closed: false }, types: { is_milestone: false })
                               .where(due_date: ...today).to_a
          moved.each { |wp| wp.update_columns(due_date: wp.due_date + shift, start_date: wp.start_date && (wp.start_date + shift)) }
          report << "Olivia's open work: #{moved.length} moved to this week" if moved.any?
        end

        # Grouped by portfolio phase on Projects (12 November 2026): Customer rollouts runs its rollouts in the PM² phases
        # of the portfolio, from the first customer in autumn 2025 to the last go-live in spring 2027.
        PORTFOLIO_PHASES = { "customer-rollouts" => [:pm2, "2025-09-01", "2027-03-31"] }.freeze

        def seed_portfolio_phases(report)
          PORTFOLIO_PHASES.each do |identifier, (way, start, finish)|
            project = ::Project.find_by(identifier:) || next
            next if ::Project::Phase.where(project:, active: true).where.not(start_date: nil).exists?

            LifeCycle.activate!(project, way, start: Date.parse(start), finish: Date.parse(finish))
            report << "Portfolio phases: #{project.name}"
          end
          report
        end

        # OpProjectOverview: Northwind is executing, with closing next. Its phases are OpenProject's, so they follow the day.
        NORTHWIND_PHASES = { 0 => ["2026-06-01", "2026-08-14"], 1 => ["2026-08-15", "2026-09-02"], 2 => ["2026-09-03", "2026-11-08"], 3 => ["2026-11-09", "2026-11-30"] }.freeze

        def seed_northwind_phases(report)
          project = ::Project.find_by(identifier: "northwind-rollout-lyon") || (return report)
          phases = ::Project::Phase.where(project:, active: true).includes(:definition).sort_by { |p| LifeCycle.order_key(p) }
          phases.each_with_index do |phase, index|
            first, last = NORTHWIND_PHASES[index]
            phase.update_columns(start_date: Date.parse(first), finish_date: Date.parse(last)) if first
          end
          report << "Northwind: executing"
        end

        # OpProjectAgifall: [name, delivers, first day, last day (from the Monday of this week), closed, days, percent, budget,
        # actual, forecast]. The running sprint starts on that Monday, as on the board.
        AGIFALL_STAGES = [
          ["Stage 1, survey", "Field survey of districts 1 to 4, cable data collected", -56, -17, true, 5, 10, 48_000, 46_300, 46_300],
          ["Stage 2, analysis and report", "Grid model, rebuild list and the phase 1 report", -14, 18, false, 7, 10, 64_000, 41_200, 66_000],
          ["Phase 2, design and tender", "Design of the rebuild and the tender, after the board reads the report", nil, nil, false, 0, 0, nil, nil, nil]
        ].freeze
        # [name, first day, last day, status, goal, done points, open points]; a point list is [subject, points, assignee, status].
        AGIFALL_SPRINTS = [
          ["S1", -56, -45, "completed", "Survey of districts 1 and 2", [["Field survey district 1", 10], ["Field survey district 2", 8]], []],
          ["S2", -42, -31, "completed", "Survey of districts 3 and 4", [["Field survey district 3", 10], ["Field survey district 4", 8]], []],
          ["S3", -14, -3, "completed", "Cable data of districts 1 and 2 in the grid model",
           [["Cable data district 1", 10], ["Cable data district 2", 8]], [["Corrections to the cable data", 2, "Sven Möller", "In development"]]],
          ["S4", 0, 11, "active", "Rebuild list for districts 3 and 4", [["Map export for the report", 4]],
           [["Rebuild list for district 3", 8, "Jana Köhler", "In development"], ["Rebuild list for district 4", 8, "Sven Möller", "New"]]],
          ["S5", 14, 18, "in_planning", "Phase 1 report written and reviewed", [], [["Phase 1 report, chapter costs", 8, "Jana Köhler", "New"]]]
        ].freeze
        AGIFALL_BOARD = [["Jens Hansen", "Executive, chairs the project board"], ["Jana Köhler", "Project manager"],
                         ["Sven Möller", "Product owner, orders the stage backlog"], ["Nina Vogt", "Team coach, runs the sprints"]].freeze

        # Olivia leads customer rollouts, so she keeps the stages of Netzausbau Nord beside Jana Köhler.
        def seed_agifall_lead(report)
          project = ::Project.find_by(identifier: "netzausbau-nord") || (return report)
          olivia = ::User.find_by(login: "olivia.brandt")
          role = ::Role.find_by(name: "Project manager")
          member = ::Member.find_by(project:, user_id: olivia&.id, entity_id: nil)
          return report unless member && role

          member.roles << role unless member.roles.include?(role)
          report << "Olivia leads Netzausbau with Jana"
        end

        # The board's last line of the stage backlog: the report goes to the project board on the stage end.
        def seed_agifall_milestone(report)
          project = ::Project.find_by(identifier: "netzausbau-nord") || (return report)
          stage = ::Planniq::Stage.of(project).find { |row| row.closed_on.nil? } || (return report)
          sprint = ::Sprint.for_project(project).order_by_date.to_a.last
          subject = "Phase 1 report to the board"
          return report if sprint.nil? || ::WorkPackage.exists?(project:, subject:)

          wp = sprint_item(project, sprint, { "subject" => subject, "type" => "Milestone", "status" => "New", "assignee" => "Jana Köhler" })
          wp.update_columns(due_date: stage.ends_on, start_date: stage.ends_on)
          report << "Netzausbau: the milestone"
        end

        def seed_agifall(report, today: Date.today)
          project = ::Project.find_by(identifier: "netzausbau-nord") || (return report)
          return report if ::Planniq::Stage.of(project).exists?

          monday = today - (today.cwday - 1)
          project.enabled_module_names = project.enabled_module_names | %w[backlogs board_view work_package_tracking]
          AGIFALL_STAGES.each_with_index do |(name, delivers, first, last, closed, days, percent, budget, actual, forecast), position|
            ::Planniq::Stage.create!(project:, position:, name:, delivers:, starts_on: first && (monday + first), ends_on: last && (monday + last),
                                     closed_on: closed ? monday + last : nil, tolerance_days: days, tolerance_percent: percent,
                                     budget:, actual_cost: actual, forecast_cost: forecast)
          end
          AGIFALL_SPRINTS.each do |name, first, last, status, goal, done, open|
            sprint = ::Sprint.new(name:, project:, start_date: monday + first, finish_date: monday + last, status:)
            sprint.save!(validate: false)
            ::SprintGoal.create!(sprint:, project:, text: goal)
            done.each do |subject, points|
              sprint_item(project, sprint, { "subject" => subject, "points" => points, "status" => "Closed", "assignee" => "Sven Möller" },
                          closed_on: [monday + last - 1, today - 1].min)
            end
            open.each { |subject, points, assignee, state| sprint_item(project, sprint, { "subject" => subject, "points" => points, "assignee" => assignee, "status" => state }) }
          end
          unless ::Planniq::RegisterItem.exists?(project:, kind: "board")
            AGIFALL_BOARD.each_with_index { |(name, detail), position| ::Planniq::RegisterItem.create!(project:, kind: "board", name:, detail:, position:) }
          end
          report << "Netzausbau: stages and sprints"
        end

        NETZAUSBAU_PHASES = [%w[2026-08-31 2026-09-11], %w[2026-09-14 2026-09-25], %w[2026-09-28 2026-11-06], %w[2026-11-09 2026-11-27], %w[2026-11-30 2026-12-18]].freeze
        NETZAUSBAU_TEXT = "Survey the power and fibre grid of four districts in the north and report what has to be rebuilt. The project board "                           "decides at the end of every stage; inside a stage the survey team works from a backlog in two-week sprints."

        # A project under way, as OpProjectAgifall: the work of this stage is running, not everything done.
        def seed_netzausbau_phases(report)
          project = ::Project.find_by(identifier: "netzausbau-nord") || (return report)
          phases = ::Project::Phase.where(project:, active: true).includes(:definition).sort_by { |p| LifeCycle.order_key(p) }
          phases.each_with_index do |phase, index|
            first, last = NETZAUSBAU_PHASES[index]
            phase.update_columns(start_date: Date.parse(first), finish_date: Date.parse(last)) if first
          end
          project.update_columns(description: NETZAUSBAU_TEXT) if project.description.blank?
          report << "Netzausbau: in its stage"
        end

        # The other trains of OpPortfolios, under Digital Schleswig-Holstein, with Olivia in them as on the board.
        MORE_TRAINS = [
          { "id" => 33, "name" => "Citizen ART", "parent" => 1, "level" => "release_train", "way" => "safe", "lead" => "Henrik Vogel", "status" => "at_risk",
            "note" => "value stream Citizen services · 2 teams" },
          { "id" => 34, "name" => "Grid ART", "parent" => 1, "level" => "release_train", "way" => "safe", "lead" => "Jana Köhler", "status" => "on_track",
            "note" => "value stream Grid and infrastructure · 1 team" },
          { "id" => 32, "name" => "Identity ART", "parent" => 30, "level" => "release_train", "way" => "safe", "lead" => "Lars Jensen", "status" => "at_risk",
            "note" => "value stream Digital workplace · 1 team" }
        ].freeze

        def seed_more_trains(report)
          settings = Attributes.seed!
          ids = { 1 => ::Project.find_by(identifier: "digital-schleswig-holstein"), 30 => ::Project.find_by(identifier: "workplace-solution-train") }
          return report unless ids.values.all?

          seed_rows({ "portfolios" => [], "projects" => MORE_TRAINS }, ids, settings, nil, report)
          engineer = ::Role.givable.find_by(name: "Release train engineer")
          MORE_TRAINS.each do |row|
            project = ::Project.find_by(identifier: identifier(row["name"]))
            lead = person(row["lead"])
            next unless project && lead && engineer

            member = ::Member.find_by(project:, principal: lead)
            member ? member.update!(roles: [engineer]) : add_member(project, lead, engineer)
          end
        end

        # OpBacklogs: what is in a running sprint is ready, what needs clarification is not, and rows carry a label.
        LABELS = {
          "Send OIDC client settings to Lyon" => "Keycloak", "Single sign-on through Keycloak" => "Keycloak",
          "Gantt PDF export drops trailing columns" => "Customer", "Prepare demo for Malmo Energi" => "Customer",
          "Quote for project lead training Kassel" => "Customer", "Keycloak realm for Lyon" => "Keycloak",
          "Login page in Lyon's colours" => "Customer"
        }.freeze

        CRITERIA = ["It works for the people it is for", "It is tested on the test environment", "The team has seen it in a review", "The docs say how it works"].freeze

        def seed_sprint_rows(report)
          ready = AgilePages.ready_field
          ::Sprint.where(status: "active").includes(:project).find_each do |sprint|
            sprint.work_packages_for(sprint.project).includes(:status).each do |wp|
              if ready
                wp.custom_field_values = { ready.id => wp.status&.name == "Needs clarification" ? "0" : "1" }
                wp.save!(validate: false)
              end
              if wp.description.blank?
                criteria = [wp.story_points.to_i / 2, 1].max.clamp(1, 4)
                wp.update_columns(description: (["Acceptance criteria:"] + Array.new(criteria) { |i| "- #{CRITERIA[i]}" }).join("\n"))
              end
              label = LABELS[wp.subject]
              next unless label && wp.category_id.nil?

              category = ::Category.find_or_create_by!(project: wp.project, name: label)
              wp.update_column(:category_id, category.id)
            end
          end
          report << "Sprint rows: ready and labelled"
        end

        # Lyon's own people on Northwind (OpMembers), and who wrote the demo's history: no work item came from the system.
        CUSTOMERS = [["Marc", "Dubois", "Customer"], ["Claire", "Martin", "Reader"]].freeze

        # OpAllWorkItems' Release 16.5 scope: the work under the epic, in its own project.
        SCOPE = ["Single sign-on through Keycloak", "Link Nextcloud project folders on rollout", "Gantt PDF export drops trailing columns",
                 "Send OIDC client settings to Lyon", "Folder link breaks on rename", "Keycloak realm for Lyon"].freeze

        def seed_release_scope(report)
          epic = ::WorkPackage.joins(:type).where(types: { name: "Epic" }, subject: "Release 16.5 scope").first || (return report)
          under = ::WorkPackage.where(project_id: epic.project_id, subject: SCOPE, parent_id: nil).to_a
          under.each do |wp|
            wp.parent = epic
            wp.save!(validate: false)
          end
          report << "Release scope: #{under.length} under the epic" if under.any?
        end

        # What the decisions of OpDecisions change, as lines in their description.
        IMPACTS = {
          "Keep the Lyon mail archive on their own server" => ["Scope: The folder feature loses one of five criteria", "Time: No change to the go-live of 2 November",
                                                               "Cost: € 0, saves 2 days", "Baseline: No change",
                                                               "Recommendation: Approve: the link stores a reference, so nothing in the rollout depends on where the mail lives."],
          "Malmo Energi pilot, project brief" => ["Scope: A pilot for 40 users in two departments", "Time: Starts 1 February 2027, three months", "Cost: € 60k from the customer rollouts budget",
                                                  "Recommendation: Approve as a pilot: it tests the rollout approach for a second customer."]
        }.freeze

        # What waits for a decision has a date (OpDecisions), and the board's dashboard is Olivia's to change.
        def seed_decision_dates(report, today: Date.today)
          olivia = ::User.find_by(login: "olivia.brandt") || (return report)
          waiting = ::WorkPackage.where(id: ::Planniq::Approval.where(state: "pending").select(:work_package_id), due_date: nil).order(:id).to_a
          waiting.each_with_index { |wp, i| wp.update_columns(due_date: today + 2 + (i * 7)) }
          IMPACTS.each do |subject, lines|
            ::WorkPackage.where(subject:).reject { |wp| wp.description.to_s.include?("Scope:") }.each do |wp|
              wp.update_columns(description: [wp.description.to_s.strip.presence, *lines].compact.join("\n\n"))
            end
          end
          ::Planniq::Dashboard.where(name: "Workplace ART, PI 26.4").update_all(user_id: olivia.id) if defined?(::Planniq::Dashboard)
          report << "Decisions: #{waiting.length} dated" if waiting.any?
        end

        def seed_customers(report)
          project = ::Project.find_by(identifier: "northwind-rollout-lyon") || (return report)
          field = ::UserCustomField.find_by(name: MembersPage::ORGANISATION)
          CUSTOMERS.each do |first, last, role_name|
            login = "#{first}.#{last}".downcase
            user = ::User.find_by(login:) || ::User.new(login:, firstname: first, lastname: last, mail: "#{login}@example.org", status: :active).tap { |u| u.save!(validate: false) }
            role = ::Role.givable.find_by(name: role_name)
            add_member(project, user, role) if role && !::Member.exists?(project:, principal: user)
            next unless field

            ::CustomValue.find_or_initialize_by(customized_type: "Principal", customized_id: user.id, custom_field_id: field.id).update!(value: "Ville de Lyon")
          end
          report << "Customers on Northwind"
        end

        def seed_authors(report)
          nobody = [::User.system.id, ::User.anonymous.id]
          olivia = ::User.find_by(login: "olivia.brandt") || (return report)
          ::WorkPackage.where(author_id: nobody).update_all(author_id: olivia.id)
          ids = ::WorkPackage.pluck(:id, :assigned_to_id).to_h
          ::Journal.where(journable_type: "WorkPackage", user_id: nobody).find_each do |journal|
            journal.update_columns(user_id: ids[journal.journable_id] || olivia.id)
          end
          report << "History has its authors"
        end

        # A wiki opens on a page it has, not on the form for a new one.
        ROLLOUT_PLAN = <<~TEXT
          Phase 2 brings all departments of Ville de Lyon onto OpenProject and Nextcloud on Monday 2 November 2026. Sign-in goes through the Lyon Keycloak realm, and every project gets a linked folder in Nextcloud so files stay in one place. This page is the plan of record; the agenda for the weekly review lives in Meetings.

          ## Scope

          - Single sign-on for 1,200 users.
          - Project folders linked from Nextcloud.
          - Mail archive stays on the Lyon server; the link stores a reference only.

          ## Go-live by site

          | Site | Users | Go-live | Owner |
          |---|---|---|---|
          | Hôtel de Ville | 420 | 2 Nov 2026 | Marc Dubois |
          | Urbanisme | 310 | 2 Nov 2026 | Marc Dubois |
          | Services techniques | 290 | 9 Nov 2026 | Tom Achterberg |
          | Bibliothèques | 180 | 16 Nov 2026 | Olivia Brandt |
        TEXT

        def seed_wiki_starts(report)
          wiki = ::Project.find_by(name: "Northwind rollout Lyon")&.wiki
          if wiki
            title = "Phase 2 rollout plan"
            ::WikiPage.new(wiki:, title:, author: ::User.find_by(login: "olivia.brandt"), text: ROLLOUT_PLAN).save! unless wiki.pages.exists?(title:)
            wiki.update_columns(start_page: title)
          end
          ::Wiki.includes(:pages).find_each do |wiki|
            titles = wiki.pages.map(&:title)
            next if titles.empty? || titles.include?(wiki.start_page)

            wiki.update_columns(start_page: titles.min)
          end
          report << "Wikis open on a page"
        end

        # OpMeetings: [title, minutes, presenter, subject of the work item, notes].
        REVIEW_AGENDA = [
          ["Welcome and goals of phase 2", 5, "Olivia Brandt", nil, "Confirm the scope for 2 November and who signs off."],
          [nil, 15, "Tom Achterberg", "Link Nextcloud project folders on rollout",
           "Demo of the folder link on the Lyon test instance.\n\n**Outcome:** not a blocker. The link stores a reference; the mail stays in the Lyon mailbox."],
          [nil, 10, "Priya Raman", "Gantt PDF export drops trailing columns", "Fix is in review, Kassel waits for it in 16.5."],
          [nil, 15, "Tom Achterberg", "Single sign-on through Keycloak",
           "Realm export received, client settings go to Lyon this week.\n\n**Outcome:** Lyon sends the redirect URIs by Friday."],
          [nil, 10, "Olivia Brandt", "Move kick-off to the afternoon", "The department head asked for an afternoon slot."]
        ].freeze

        # OpMeetings' participants and their replies.
        REVIEW_PEOPLE = { "Olivia Brandt" => :accepted, "Tom Achterberg" => :accepted, "Priya Raman" => :accepted, "Marc Dubois" => :needs_action }.freeze

        # OpSolutionTrainWorkItems: [subject, type, status, assignee, parent]; C-4 and the two epics are in the fixture.
        TRAIN_ITEMS = [
          ["Federated sign-on for all 11 districts", "Epic", "In development", "Lars Jensen", nil],
          ["Project folders that follow the project", "Capability", "In review", "Tom Achterberg", "Release 16.5"],
          ["Federated sign-on, by group of districts", "Capability", "In development", "Lars Jensen", "Federated sign-on for all 11 districts"],
          ["Shared audit log for both products", "Capability", "New", "Lars Jensen", "Federated sign-on for all 11 districts"],
          ["Mail archive linked to work items", "Capability", "New", "Olivia Brandt", "Nextcloud folders for every project"],
          ["Audit log format is not agreed in time", "Risk", "New", "Lars Jensen", nil]
        ].freeze

        TRAIN_ROLES = [["Maren Clausen", "Solution train engineer"], ["Hauke Jessen", "Solution management"], ["Lars Jensen", "Solution architect"], ["Anke Petersen", "Business owner"]].freeze
        TRAIN_DEPENDENCIES = [
          ["Keycloak realm per district, for one sign-on", "Identity ART delivers to Workplace ART", "I2", "watch"],
          ["Board counts after a filter, for the solution demo", "Team Core delivers to the demo of both trains", "I1", "ok"],
          ["Audit log format agreed, for the shared audit log", "Both trains, decided by the solution architect", "I3", "out"]
        ].freeze

        def seed_train_items(report)
          project = ::Project.find_by(identifier: "workplace-solution-train") || (return report)
          TRAIN_ITEMS.each do |subject, type, status, assignee, parent|
            next if ::WorkPackage.exists?(project:, subject:)

            make_work_item(project, { "subject" => subject, "type" => type, "status" => status, "assignee" => assignee }, {})
          end
          TRAIN_ITEMS.each do |subject, _type, _status, _assignee, parent|
            next unless parent

            ::WorkPackage.where(project:, subject:).update_all(parent_id: ::WorkPackage.find_by(project:, subject: parent)&.id)
          end
          ::WorkPackage.where(project:, subject: "One sign-on").update_all(parent_id: ::WorkPackage.find_by(project:, subject: "Release 16.5")&.id)
          pi = ::Planniq::ProgramIncrement.current_for(project)
          days = ["Project folders that follow the project", "Federated sign-on, by group of districts", "Shared audit log for both products", "Mail archive linked to work items"]
          days.each_with_index do |subject, index|
            ::WorkPackage.where(project:, subject:, due_date: nil).update_all(due_date: pi.start_date + (14 * (index + 1))) if pi
          end
          TRAIN_ROLES.each_with_index do |(name, detail), position|
            ::Planniq::RegisterItem.find_or_create_by!(project:, kind: "board", name:) { |row| row.assign_attributes(detail:, position:) }
          end
          TRAIN_DEPENDENCIES.each_with_index do |(name, detail, note, state), position|
            ::Planniq::RegisterItem.find_or_create_by!(project:, kind: "dependency", name:) { |row| row.assign_attributes(detail:, note:, state:, position:) }
          end
          report << "Solution train: its work items"
        end

        # OpProjectWaterfall: [stage, delivers, start, end, closed, budget, actual, progress, gate].
        WATERFALL_STAGES = [
          ["Initiation", "Business case and project initiation documentation", "2026-02-02", "2026-05-18", true, 40_000, 38_000, 100, "Authorised 18 May"],
          ["Design", "Target architecture, rack and network design", "2026-05-19", "2026-09-02", true, 150_000, 146_000, 100, "End stage assessment passed 2 Sep"],
          ["Build", "Racks, power, network core and storage in the new hall", "2026-09-03", "2026-11-12", false, 310_000, 184_000, 62, "End stage assessment 12 Nov"],
          ["Test and migration", "Tests, then migration weekends per service group", "2026-11-13", "2027-03-26", false, 280_000, nil, 0, "Stage boundary planned 26 Mar"],
          ["Closure", "Old rooms emptied, handover to operations, lessons", "2027-03-27", "2027-06-30", false, 120_000, nil, 0, "Project closure planned 30 Jun"]
        ].freeze
        WATERFALL_TOLERANCES = [
          ["Time", "Stage ends 12 Nov, plus or minus 2 weeks", "Forecast 30 Nov, 18 days late", "out"], ["Cost", "Stage budget € 310k, plus or minus 5 %", "Forecast € 302k", "ok"],
          ["Scope", "All must-have products of the stage plan", "1 should-have moved to stage 4", "watch"], ["Quality", "Each product passes its quality review", "7 of 7 reviews passed", "ok"],
          ["Risk", "No unowned risk above medium", "1 high risk, owned", "watch"], ["Benefits", "Old rooms closed by June 2027", "On track", "ok"]
        ].freeze
        WATERFALL_PACKAGES = [
          ["WP3.1 Racks and power in hall B", "Sven Möller", 100, "2026-10-01", "Closed"], ["WP3.2 Network core and uplinks", "Sven Möller", 55, "2026-11-30", "In development"],
          ["WP3.3 Storage arrays installed and tested", "Petra Lange", 40, "2026-11-06", "In development"], ["WP3.4 Security accreditation of the hall", "Bernd Krüger", 0, "2026-11-12", "New"]
        ].freeze
        WATERFALL_BOARD = [["Anke Petersen", "Executive, owns the business case"], ["Jens Hansen", "Senior user, for the state services"], ["Sven Möller", "Senior supplier, data centre operator"],
                           ["Bernd Krüger", "Project manager"], ["Maren Clausen", "Project assurance"]].freeze
        # [package, days before today's Friday, done, next, issues, author, tolerance, warning]
        WATERFALL_CHECKPOINTS = [
          ["WP3.2", "Uplinks to both providers patched", "Install the core once the switches arrive", "Four switches delayed by the supplier", "Sven Möller", "Time tolerance out", true],
          ["WP3.3", "Two of five storage arrays installed", "Arrays 3 to 5, burn-in tests", nil, "Petra Lange", "Within tolerance", false],
          ["WP3.4", "Accreditation scope agreed with the auditor", "Start the audit, one week late", "Auditor available a week later than planned", "Bernd Krüger", "Time tolerance at risk", true]
        ].freeze

        def seed_waterfall(report, today: Date.today)
          project = ::Project.find_by(identifier: "server-migration-kiel") || (return report)
          return report if ::Planniq::Stage.of(project).exists?

          WATERFALL_STAGES.each_with_index do |(name, delivers, from, to, closed, budget, actual, progress, gate), position|
            ::Planniq::Stage.create!(project:, position:, name:, delivers:, starts_on: Date.parse(from), ends_on: Date.parse(to), closed_on: closed ? Date.parse(to) : nil,
                                     budget:, actual_cost: actual, forecast_cost: actual, progress:, gate:, tolerance_days: 14, tolerance_percent: 5)
          end
          WATERFALL_TOLERANCES.each_with_index do |(name, detail, note, state), position|
            ::Planniq::RegisterItem.create!(project:, kind: "tolerance", name:, detail:, note:, state:, position:)
          end
          WATERFALL_BOARD.each_with_index { |(name, detail), position| ::Planniq::RegisterItem.create!(project:, kind: "board", name:, detail:, position:) }
          WATERFALL_PACKAGES.each do |subject, assignee, done, due, status|
            wp = make_work_item(project, { "subject" => subject, "type" => "Deliverable", "status" => status, "assignee" => assignee, "due" => due }, {})
            wp.update_columns(done_ratio: done)
          end
          friday = today - ((today.cwday + 2) % 7)
          WATERFALL_CHECKPOINTS.each do |package, done, next_work, issues, author, tolerance, warning|
            ::Planniq::Checkpoint.create!(project:, package:, reported_on: friday, done:, next_work:, issues:, author:, tolerance:, warning:)
          end
          report << "Server migration: stages, tolerances and checkpoints"
        end

        # OpLogs' risk columns: a ROAM state and a response on the risks of the demo.
        def seed_risk_details(report)
          field = ::WorkPackageCustomField.find_by(name: "ROAM") || (return report)
          owned = ::CustomOption.find_by(custom_field_id: field.id, value: "Owned") || (return report)
          ::WorkPackage.joins(:type).where(types: { name: "Risk" }).includes(:status).find_each do |risk|
            unless ::CustomValue.exists?(customized_type: "WorkPackage", customized_id: risk.id, custom_field_id: field.id)
              ::CustomValue.create!(customized_type: "WorkPackage", customized_id: risk.id, custom_field_id: field.id, value: owned.id.to_s)
            end
            risk.update_columns(description: "Reduce: the owner reports on it at the next board.") if risk.description.blank?
          end
          report << "Risks: ROAM and response"
        end

        # A portfolio plans a PI across its trains: every train of Digital Schleswig-Holstein is in PI 26.4.
        def seed_portfolio_pis(report)
          workplace = ::Project.find_by(name: "Workplace ART")
          source = workplace && ::Planniq::ProgramIncrement.current_for(workplace) or return report
          ["Citizen ART", "Grid ART", "Identity ART"].each do |name|
            art = ::Project.find_by(name:) or next
            next if ::Planniq::ProgramIncrement.exists?(project: art, name: source.name)

            source.dup.tap { |pi| pi.project = art }.save!
          end
          report
        end

        # OpMembers: a Project admin changes settings, modules and members; Olivia is one in her project.
        def seed_project_admin(report)
          manager = ::Role.find_by(name: "Project manager") or return report
          role = ::ProjectRole.find_or_create_by!(name: "Project admin") { |r| r.permissions = manager.permissions }
          olivia = ::User.find_by(login: "olivia.brandt")
          project = ::Project.find_by(name: "Northwind rollout Lyon")
          member = project && olivia && ::Member.find_by(project:, principal: olivia, entity_id: nil)
          member.roles << role if member && !member.roles.include?(role)
          report
        end

        # OpProgramme: the tranches of the data centre move, each with its milestones.
        TRANCHES = [["Tranche 1, prepare", "Business case, new hall leased, program office in place", -240, -130, [["Business case approved", -230], ["Hall B handed over", -180]]],
                    ["Tranche 2, build", "Hall B built, network designed, first service group ready", -129, 27, [["Hall B ready", 6], ["Program review", 27]]],
                    ["Tranche 3, move and close", "Migration weekends, old rooms emptied and returned", 28, 236, [["Last service moved", 175], ["Old rooms closed", 236]]]].freeze

        # OpPortfolioPage: who manages each portfolio, and when its board meets next.
        def seed_portfolio_fields(report)
          Attributes.seed!
          ::Project.where(workspace_type: "portfolio").active.find_each do |portfolio|
            manager = ::User.find_by(login: "jens.hansen") if portfolio.identifier == "digital-schleswig-holstein"
            manager ||= ::User.find_by(id: Attributes.lead_id(portfolio))
            Attributes.store!(portfolio, :manager, manager.id) if manager && !Attributes.stored(portfolio, :manager)
            Attributes.store!(portfolio, :next_board, Date.current + 13) unless Attributes.stored(portfolio, :next_board)
          end
          report
        end

        def seed_tranches(report, today: Date.current)
          program = ::Project.find_by(identifier: "data-centre-move-kiel") or return report
          return report if ::Planniq::Stage.where(project: program).exists?

          type = ::Type.find_by(name: "Milestone")
          TRANCHES.each_with_index do |(name, delivers, from, to, gates), i|
            ::Planniq::Stage.create!(project: program, position: i, name:, delivers:, starts_on: today + from, ends_on: today + to, closed_on: (today + to if to.negative?))
            gates.each do |subject, day|
              wp = ::WorkPackage.new(project: program, type:, subject:, author: ::User.find_by(login: "admin") || ::User.system, priority: ::IssuePriority.default,
                                     status: ::Status.default, start_date: today + day, due_date: today + day)
              wp.save!(validate: false)
            end
          end
          report
        end

        # OpTeam: what a Scrum team delivers for. OpSprints: the review, retrospective and planning of the running sprint.
        DELIVERS = { "Team Lyon" => "Northwind rollout Lyon", "Team Core" => "OpenProject core" }.freeze
        SPRINT_EVENTS = [["Sprint review", 14, 0, 1.0], ["Retrospective", 15, 30, 1.0], ["Sprint planning", 10, 0, 2.0], ["Refinement", 10, 0, 1.0]].freeze

        def seed_team_events(report)
          Attributes.seed!
          olivia = ::User.find_by(login: "olivia.brandt")
          DELIVERS.each do |team, target|
            project = ::Project.find_by(name: team) or next
            Attributes.store!(project, :delivers_for, target) unless Attributes.stored(project, :delivers_for)
            sprint = ::Sprint.for_project(project).order_by_date.to_a.find(&:active?) or next
            following = ::Sprint.for_project(project).in_planning.order_by_date.to_a.find { |s| s.start_date && s.start_date > sprint.finish_date }
            SPRINT_EVENTS.each do |title, hour, minute, duration|
              day = case title
                    when "Sprint planning" then following&.start_date
                    when "Refinement" then following && (following.start_date + 2)
                    else sprint.finish_date
                    end
              next if day.nil? || ::Meeting.where(project:, title:).where(start_time: day.beginning_of_day..day.end_of_day).exists?

              ::Meeting.new(project:, author: olivia, title:, duration:, location: "Nextcloud Talk",
                            start_time: Time.zone.local(day.year, day.month, day.day, hour, minute)).save!(validate: false)
            end
          end
          report
        end

        # OpMembers: someone who has not accepted the invitation yet, so Resend has someone to go to.
        def seed_invited_member(report)
          project = ::Project.find_by(name: "Northwind rollout Lyon") or return report
          user = ::User.find_by(login: "lena.schulz")
          unless user
            user = ::User.new(login: "lena.schulz", firstname: "Lena", lastname: "Schulz", mail: "lena.schulz@example.org", status: :invited)
            user.save!(validate: false)
          end
          add_member(project, user, ::Role.givable.find_by(name: "Reader") || role("Member")) unless ::Member.exists?(project:, principal: user)
          report
        end

        # OpPortfolios: each train has a Scrum team, so a portfolio's PI planner has something on every row.
        ART_TEAMS = [{ "id" => 133, "train" => "Citizen ART", "name" => "Team Portal", "lead" => "Henrik Vogel",
                       "features" => ["Book appointments online", "Citizen account on the portal", "Forms in plain language", "Status of a request"] },
                     { "id" => 134, "train" => "Grid ART", "name" => "Team Field", "lead" => "Jana Köhler",
                       "features" => ["Field reports on the tablet", "Grid map for the crews", "Outage notices", "Spare parts per site"] },
                     { "id" => 132, "train" => "Identity ART", "name" => "Team Identity", "lead" => "Lars Jensen",
                       "features" => ["Single sign-on for the portal", "Roles from the directory", "Two factors for administrators", "Leavers lose access the same day"] }].freeze

        def seed_art_teams(report, today: Date.today)
          settings = Attributes.seed!
          type = ::Type.find_by(name: "Feature")
          admin = ::User.find_by(login: "admin") || ::User.admin.first
          ART_TEAMS.each do |row|
            train = ::Project.find_by(name: row["train"]) or next
            pi = ::Planniq::ProgramIncrement.current_for(train) or next
            next if ::Project.exists?(identifier: identifier(row["name"]))

            team = { "id" => row["id"], "name" => row["name"], "parent" => :train, "level" => "scrum_team", "way" => "scrum", "lead" => row["lead"], "status" => "on_track" }
            project = create_project(team, { train: train }, settings, nil)
            project.enabled_module_names = project.enabled_module_names | %w[backlogs board_view work_package_tracking time_tracking]
            attach_types(project)
            pi.iteration_list.reject { |it| it[:ip] }.each_with_index do |it, i|
              status = if it[:finish] < today then "completed" else (it[:start] <= today ? "active" : "in_planning") end
              sprint = ::Sprint.new(name: "Sprint #{21 + i}", project:, start_date: it[:start], finish_date: it[:finish], status:)
              sprint.save!(validate: false)
              ::Planniq::SprintNote.create!(sprint:, capacity: 24)
              subject = row["features"][i] or next
              wp = ::WorkPackage.new(project:, type:, subject:, author: admin, priority: ::IssuePriority.default, status: ::Status.default,
                                     start_date: it[:start], due_date: it[:finish], sprint_id: sprint.id, story_points: 13 + (3 * i))
              wp.save!(validate: false)
            end
            report << "Team of #{train.name}: #{project.name}"
          end
          report
        end

        # The demo's stage costs add up to what Finances says is spent. Stage cost stays entered, not worked out from
        # hours (ADR 0031); this only makes the two seeded sets agree. Budgets follow when they do not already make up
        # the project's budget. Safe to run again.
        def seed_stage_costs(report)
          ::Planniq::Stage.distinct.pluck(:project_id).each do |id|
            stages = ::Planniq::Stage.where(project_id: id).where.not(actual_cost: nil).order(:position, :id).to_a
            figures = MoneyPages.figures([id])[id]
            sum = stages.sum { |s| s.actual_cost.to_f }
            next if sum.zero? || figures[:spent].zero?

            factor = figures[:spent] / sum
            whole = ::Planniq::Stage.where(project_id: id).sum(:budget).to_f.round == figures[:budget].round
            left = figures[:spent].round
            stages.each_with_index do |stage, i|
              actual = i == stages.length - 1 ? left : (stage.actual_cost.to_f * factor).round(-2)
              left -= actual
              changes = { actual_cost: actual, forecast_cost: stage.forecast_cost && [(stage.forecast_cost.to_f * factor).round(-2), actual].max }
              changes[:budget] = (stage.budget.to_f * factor).round(-3) unless whole || stage.budget.nil?
              stage.update_columns(changes)
            end
          end
          report
        end

        # OpIntake: the brief of each request, in lines of its description.
        REQUEST_BRIEFS = {
          "Appointment booking for citizens" => ["Epic", "Citizens call the service desk to book", "Business value for citizens, G-2", "€ 45k of the lean budget", "PI 27.1",
                                                 "Score it at the next portfolio sync."],
          "Backup site Flensburg" => ["Project", "One site carries every state service", "Follows the data centre move", "€ 180k, fixed", "Spring 2027",
                                      "Finish the job size with the program manager."],
          "Open data portal" => ["Epic", "Open data sits in separate departments", "Fits G-2", "€ 30k of the lean budget", "PI 27.2", "Agree the job size at the portfolio sync."],
          "Malmo Energi pilot" => ["Project", "Malmo Energi wants OpenProject and Nextcloud for 120 users", "120 users", "€ 86k, fixed", "1 February 2027",
                                   "Ask for changes: the brief has no business case yet."],
          "Second data centre network ring" => ["Project", "One network ring between the halls", "Follows the data centre move", "€ 140k, fixed", "2027", "Running as a project."]
        }.freeze

        def seed_request_briefs(report)
          REQUEST_BRIEFS.each do |subject, (kind, problem, why, budget, wanted, following)|
            wp = ::WorkPackage.joins(:type).where(types: { name: "Request" }).find_by(subject:) or next
            next if wp.description.to_s.include?("Problem: ")

            lines = ["Becomes: #{kind}", "Problem: #{problem}", "Why: #{why}", "Budget asked: #{budget}", "Wanted from: #{wanted}", "Next: #{following}"]
            wp.update_columns(description: [wp.description.presence, *lines].compact.join("\n"))
          end
          report
        end

        # OpTests: the plan of the release, with its suites and who signs it off.
        def seed_test_plans(report, today: Date.current)
          project = ::Project.find_by(name: "Northwind rollout Lyon") or return report
          return report if ::Planniq::TestPlan.exists?(project:)

          ::Planniq::TestPlan.create!(project:, name: "1.4 acceptance", release: "Release 1.4.0", sign_off: "Priya Raman", sign_off_on: today + 10, suites: %w[Folders Sign-on])
          ::Planniq::TestPlan.create!(project:, name: "Pipeline checks", release: "Every build", suites: %w[Pipeline])
          report
        end

        # OpPortfolios: an epic for each saved view: a high WSJF, one at risk, and one in classic work.
        def seed_kanban_views(report)
          settings = Attributes.read
          keys = %w[wsjf_value_field wsjf_time_field wsjf_risk_field wsjf_size_field]
          { "Nextcloud folders for every project" => [8, 7, 5, 2], "Federated sign-on for all 11 districts" => [8, 8, 4, 2] }.each do |subject, scores|
            wp = ::WorkPackage.where("subject LIKE ?", "#{subject}%").first or next
            keys.zip(scores).each do |key, value|
              record = ::CustomValue.find_or_initialize_by(customized_type: "WorkPackage", customized_id: wp.id, custom_field_id: settings[key])
              record.value = value.to_s
              record.save!(validate: false)
            end
          end
          risky = ::WorkPackage.where("subject LIKE ?", "Federated sign-on%").first
          risky&.update_columns(status_id: ::Status.find_by(name: "At risk")&.id || risky.status_id)
          project = ::Project.find_by(identifier: "server-migration-kiel")
          type = ::Type.find_by(name: "Epic")
          if project && type && !::WorkPackage.exists?(project:, type:)
            ::Project.reflect_on_association(:project_types).klass.find_or_create_by!(project_id: project.id, type_id: type.id)
            ::WorkPackage.new(project:, type:, subject: "Move the state services to hall B", author: ::User.find_by(login: "admin") || ::User.system,
                              priority: ::IssuePriority.default, status: ::Status.find_by(name: "In development") || ::Status.default).save!(validate: false)
          end
          report
        end

        # OpSprints: what the reviews of Team Lyon brought.
        def seed_sprint_reviews(report)
          project = ::Project.find_by(name: "Team Lyon") or return report
          ::Sprint.for_project(project).order_by_date.to_a.select(&:completed?).last(4).each_with_index do |sprint, i|
            note = ::Planniq::SprintNote.find_by(sprint_id: sprint.id) or next
            note.update_columns(feedback_items: note.feedback_items || (3 + i), stakeholders: note.stakeholders || "Ville de Lyon, Olivia Brandt")
          end
          report
        end

        # Gravatar off: with it on, everyone without a photo goes to gravatar.com, which leaks a hash of their e-mail address
        # and hides the portraits (docs/production.md). An organisation that wants it turns it on again.
        def seed_no_gravatar(report)
          Setting.plugin_openproject_avatars = Setting.plugin_openproject_avatars.to_h.merge("enable_gravatars" => false)
          report << "Gravatar off"
        end

        # OpenProject refuses every change to a work item with work and remaining work but no % complete, so a seeded
        # item could not be touched: not moved, not marked ready, not rescheduled. The percentage follows from the two.
        def seed_progress(report)
          items = ::WorkPackage.where(done_ratio: nil).where.not(estimated_hours: [nil, 0]).where.not(remaining_hours: nil)
          count = items.update_all("done_ratio = GREATEST(0, LEAST(100, ROUND((estimated_hours - remaining_hours) / estimated_hours * 100)))")
          report << "% complete worked out on #{count} work items"
        end

        # A chain of follows relations in Data centre move Kiel, so that the Gantt chart has a critical path to show.
        def seed_critical_path(report)
          project = ::Project.find_by(identifier: "data-centre-move-kiel")
          return unless project

          items = ::WorkPackage.where(project:).where.not(start_date: nil).where.not(due_date: nil).order(:due_date).to_a
          items = items.reject { |wp| ::WorkPackage.exists?(parent_id: wp.id) }
          chain = items.each_with_object([]) { |wp, list| list << wp if list.empty? || wp.start_date > list.last.due_date }
          chain.each_cons(2) do |before, later|
            next if ::Relation.exists?(from_id: later.id, to_id: before.id)

            ::Relation.new(from: later, to: before, relation_type: "follows").save(validate: false)
          end
          report << "Critical path: #{chain.length} linked items"
        end

        # Owners and schedules on the reports of Finances, as OpFinances shows them.
        def seed_report_settings(report)
          owner = ::User.find_by(login: "olivia.brandt") || ::User.active.not_builtin.first
          { "months" => "monthly", "forecast" => "weekly", "tolerances" => "weekly", "invoices" => "monthly" }.each do |key, schedule|
            ::Planniq::ReportSetting.for(key).update!(owner:, schedule:)
          end
          report << "Reports with an owner: #{::Planniq::ReportSetting.count}"
        end

        # Audit: the demo's hours were all entered at once. They count as entered on their day, but for a few late ones.
        def seed_booking_dates(report)
          ::TimeEntry.where("created_at::date > spent_on + 10").update_all("created_at = spent_on + interval '17 hours'")
          ::TimeEntry.where(spent_on: ..(Date.current << 2)).order(spent_on: :desc).limit(4).each do |entry|
            entry.update_columns(created_at: entry.spent_on.end_of_month + 12)
          end
          report
        end

        # The portfolio Roadmap by program increment (OpPortfolioRoadmaps, 9 November 2026): the epics and capabilities
        # of the Workplace solution train without dates get the increments the board gives them. Only where none is set.
        ROADMAP_DATES = {
          "Nextcloud folders for every project" => ["2027-01-11", "2027-06-25"],
          "Federated sign-on for all 11 districts" => ["2026-10-12", "2027-06-25"],
          "Project folders that follow the project" => ["2026-10-12", "2026-12-18"],
          "Federated sign-on, by group of districts" => ["2026-11-09", "2027-04-02"],
          "Shared audit log for both products" => ["2027-01-11", "2027-04-02"],
          "Mail archive linked to work items" => ["2027-04-12", "2027-06-25"],
          "Move the state services to hall B" => ["2026-11-02", "2027-03-26"]
        }.freeze

        def seed_roadmap_dates(report)
          ROADMAP_DATES.each do |subject, (from, to)|
            ::WorkPackage.joins(:type).where(subject:, start_date: nil, due_date: nil, types: { name: %w[Epic Capability] })
                         .update_all(start_date: Date.parse(from), due_date: Date.parse(to))
          end
          report
        end

        # How are we feeling today?: the team answered the last five working days (9 November 2026); the demo person
        # has not answered today yet. Only days without answers are filled.
        def seed_moods(report, today: Date.today)
          users = ::User.active.where(type: "User").where.not(login: %w[admin]).order(:id).limit(24).to_a
          demo_login = ::User.find_by(firstname: "Olivia", lastname: "Brandt")&.login
          day = today
          5.times do |i|
            day -= 1 while day.saturday? || day.sunday?
            if ::Planniq::Mood.where(day:).none?
              users.each_with_index do |user, n|
                next if (n + i) % 5 == 4 || (i.zero? && (n.even? || user.login == demo_login))

                pick = ::Planniq::Mood::MOODS[[0, 1, 1, 2, 1, 0, 2, 3, 1, 4][(n * 7 + i * 3) % 10]]
                ::Planniq::Mood.create!(user:, day:, mood: pick)
              end
            end
            day -= 1
          end
          report
        end

        # More wikis on the global Wiki (10 November 2026): the service desk's knowledge base and the wikis of two
        # customer projects. Only pages that do not exist yet.
        MORE_WIKIS = {
          "service-desk" => [["Knowledge base", "Answers to the questions the desk gets most."], ["Reset two-factor login", "How a user gets a new second factor."], ["VPN for new colleagues", "Who asks, who approves, how long it takes."]],
          "website-relaunch-kiel" => [["Page templates", "Header, footer and the three page types."], ["Content migration plan", "Which pages move, which go, who checks."]],
          "citizen-portal-flensburg" => [["Accessibility checklist", "The WCAG 2.2 items we test each sprint."], ["Login flows", "Sign-on for citizens and for staff."]]
        }.freeze

        def seed_more_wikis(report)
          author = ::User.active.where(type: "User").where.not(login: "admin").first
          MORE_WIKIS.each do |identifier, list|
            project = ::Project.find_by(identifier:)
            next unless project

            project.enabled_module_names = (project.enabled_module_names | ["wiki"])
            wiki = project.wiki || ::Wiki.create!(project:, start_page: "Wiki")
            list.each do |title, text|
              next if ::WikiPage.exists?(wiki_id: wiki.id, title:)

              ::WikiPage.create!(wiki:, title:, text:, author:)
            end
          end
          report
        end

        # OpSprints: a goal that was partly met.
        def seed_sprint_partly(report)
          goal = ::SprintGoal.find_by(text: "Mail and calendar move for 400 users.")
          note = goal && ::Planniq::SprintNote.find_by(sprint_id: goal.sprint_id)
          note&.update_columns(goal_partly: true)
          report
        end

        # The demo's hours arrive as one large booking per project. Spread over seven months and the activities, with the
        # same total, so the charts on Finances have something to show. A spread project has no large booking left.
        SPREAD_FROM = 100

        def seed_spread_hours(report, today: Date.today)
          activities = ::TimeEntryActivity.where(active: true).order(:position).to_a
          return report if activities.empty?

          ::TimeEntry.where(hours: SPREAD_FROM..).find_each do |entry|
            total = entry.hours.to_f
            cost = entry.costs.to_f
            7.times do |i|
              share = [10, 12, 13, 15, 16, 17, 17][i] / 100.0
              part = entry.dup
              part.spent_on = (today << (7 - i)).change(day: 15)
              part.hours = (total * share).round(2)
              part.costs = (cost * share).round(2) if cost.positive?
              part.activity = activities[i % activities.length]
              part.save!(validate: false)
            end
            entry.destroy
          end
          report << "Hours spread over the months"
        end

        # OpFinances, Billing: [project, customer, kind, milestones, value, unbilled, next invoice, [[number, amount, days since it was issued, paid]]].
        DEMO_CONTRACTS = [
          ["Northwind rollout Lyon", "Ville de Lyon", "fixed", 3, 186_000, 0, "Go-live phase 2: € 56k", [["2026-041", 62_000, 90, true], ["2026-058", 50_000, 20, false]]],
          ["Netzausbau Nord", "Netzausbau Nord GmbH", "time", 0, 120_000, 9_600, "October hours", [["2026-044", 22_600, 80, true], ["2026-052", 10_000, 50, true], ["2026-055", 8_400, 45, false]]],
          ["Web presence renewal", "Stadt Kiel", "fixed", 2, 140_000, 0, "Launch, Jan 2027", [["2026-049", 70_000, 60, true]]],
          ["Project lead training Kassel", "Kassel training fund", "fixed", 1, 5_000, 0, nil, [["2026-051", 5_000, 55, true]]]
        ].freeze
        DEMO_COMMITMENTS = [
          ["Server migration Kiel", "PO-2026-118", "Kieler Rechenzentrum, switches", 38_000, "On delivery, early Nov"],
          ["Records archive migration", "PO-2026-121", "Scan service Nord, scanning shift", 14_000, "Monthly from Dec, if CR-6 is approved"],
          ["Workplace ART", "PO-2026-104", "Nextcloud GmbH, support", 22_500, "Quarterly, 1 Jan"]
        ].freeze

        def seed_billing(report, today: Date.today)
          DEMO_CONTRACTS.each do |name, customer, kind, milestones, value, unbilled, next_invoice, invoices|
            project = ::Project.find_by(name:) || next
            next if ::Planniq::Contract.exists?(project:)

            contract = ::Planniq::Contract.create!(project:, customer:, kind:, milestones:, value:, unbilled:, next_invoice:)
            invoices.each do |number, amount, days, paid|
              issued = today - days
              contract.invoices.create!(number:, amount:, issued_on: issued, due_on: issued + 30, paid_on: paid ? issued + 25 : nil)
            end
          end
          DEMO_COMMITMENTS.each do |name, number, supplier, amount, expected|
            project = ::Project.find_by(name:) || next
            ::Planniq::Commitment.find_or_create_by!(project:, number:) { |row| row.assign_attributes(supplier:, amount:, expected:) }
          end
          report << "Billing: contracts, invoices and commitments"
        end

        # OpReports: the two widgets on the dashboards of the demo, and milestones that have moved since they were planned.
        def seed_report_extras(report)
          { "Portfolio money" => "team_cost", "Work across projects" => "milestone_trend" }.each do |name, key|
            dashboard = ::Planniq::Dashboard.find_by(name:) || next
            layout = Reports.normalise(dashboard.layout)
            next if layout.any? { |widget| widget["key"] == key }

            dashboard.update!(layout: Reports.normalise(layout + [{ "key" => key }]))
          end
          { "Go-live Lyon phase 2" => 7, "Phase 1 report to the board" => 14 }.each do |subject, days|
            wp = ::WorkPackage.find_by(subject:) || next
            first = ::Journal.where(journable: wp).order(:version).first
            data = first&.data
            data.update_columns(due_date: wp.due_date - days) if data && wp.due_date && data.due_date == wp.due_date
          end
          report
        end

        def seed_review_people(report)
          project = ::Project.find_by(name: "Northwind rollout Lyon") || (return report)
          meeting = ::Meeting.where(project:, title: "Rollout review Lyon, phase 2").order(:start_time).last || (return report)
          people = ::User.active.select { |user| REVIEW_PEOPLE.key?(user.name) }
          return report if people.empty?

          meeting.participants.where.not(user_id: people.map(&:id)).delete_all
          people.each do |user|
            row = meeting.participants.find_or_initialize_by(user_id: user.id)
            row.invited = true
            row.participation_status = REVIEW_PEOPLE[user.name]
            row.save!(validate: false)
          end
          report << "The Lyon review has its participants"
        end

        def seed_review_agenda(report)
          project = ::Project.find_by(name: "Northwind rollout Lyon") || (return report)
          meeting = ::Meeting.where(project:, title: "Rollout review Lyon, phase 2").order(:start_time).last || (return report)
          return report if meeting.agenda_items.where.not(work_package_id: nil).exists?

          section = meeting.sections.first
          meeting.agenda_items.destroy_all
          people = ::User.active.to_a.index_by(&:name)
          REVIEW_AGENDA.each_with_index do |(title, minutes, presenter, subject, notes), index|
            item = ::WorkPackage.find_by(project:, subject:) if subject
            ::MeetingAgendaItem.new(meeting:, meeting_section: section, title: item ? nil : (title || subject), notes:, position: index + 1, author: people["Olivia Brandt"],
                                    duration_in_minutes: minutes, presenter: people[presenter], work_package: item,
                                    item_type: item ? :work_package : :simple).save!(validate: false)
          end
          report << "The Lyon review has its agenda"
        end

        # OpAllBoards' list: [project, board].
        BOARDS = [
          ["Northwind rollout Lyon", "Status board"], ["Northwind rollout Lyon", "Team board"], ["OpenProject core", "Release 16.5"],
          ["OpenProject core", "Bug triage"], ["Netzausbau Nord", "Field work"], ["Project lead training Kassel", "Training preparation"],
          ["Web presence renewal", "Launch board"], ["Grants portal", "Portal sprint 4"], ["Workplace ART", "Program board, PI 26.4"],
          ["Server migration Kiel", "Stage 3 work packages"], ["Records archive migration", "PM² work plan"]
        ].freeze

        def seed_boards(report)
          BOARDS.each do |project_name, name|
            project = ::Project.find_by(name: project_name) || next
            next if ::Boards::Grid.exists?(project:, name:)

            ::Boards::Grid.new(project:, name:, row_count: 1, column_count: 4, options: { "type" => "free" }).save!(validate: false)
          end
          report << "Boards: #{::Boards::Grid.where(name: BOARDS.map(&:last)).count}"
        end

        # How far an item in this status is, for the full view's progress bar.
        PROGRESS = { "In development" => 30, "In review" => 60, "On hold" => 20 }.freeze
        WORK_BY_TYPE = { "Epic" => 120, "Feature" => 40, "User story" => 16, "Task" => 8, "Bug" => 6 }.freeze

        # The full view of a work item: a description with its checklist, someone accountable, the work planned and left.
        def seed_work_item_details(report)
          olivia = ::User.find_by(login: "olivia.brandt") || (return report)
          ::WorkPackage.includes(:type, :status, :project).find_each do |item|
            work = WORK_BY_TYPE[item.type.name]
            next if work.nil?

            done = item.status.is_closed
            changes = {}
            changes[:description] = work_item_text(item, done) if item.description.blank?
            changes[:responsible_id] = olivia.id if item.responsible_id.nil?
            changes.merge!(estimated_hours: work, remaining_hours: done ? 0 : work) if item.estimated_hours.nil?
            share = PROGRESS[item.status.name]
            changes.merge!(done_ratio: share, remaining_hours: (work * (100 - share) / 100.0).round(1)) if share && item.done_ratio.to_i.zero?
            item.update_columns(changes) if changes.any?
          end
          report << "Work items have their details"
        end

        def work_item_text(item, done)
          box = done ? "x" : " "
          "#{item.subject}, for #{item.project.name}.\n\n**Done when**\n\n- [x] Agreed with the project lead\n" \
            "- [#{box}] Tested on the staging instance\n- [#{box}] Described in the release notes\n"
        end

        # OpPeople's profile fields, which Account settings shows: [location, working time, skills].
        PROFILES = {
          "Olivia Brandt" => ["Kiel", "36 h, Monday to Friday", "PM², SAFe, customer rollouts"], "Tom Achterberg" => ["Kiel", "40 h", "Ruby, Keycloak, OpenID Connect"],
          "Priya Raman" => ["Hamburg, remote", "40 h", "Ruby, PDF export, testing"], "Lars Jensen" => ["Kiel", "40 h", "Architecture, Keycloak, Rails"],
          "Jana Köhler" => ["Husum", "40 h", "QGIS, cable data, surveying"], "Henrik Vogel" => ["Flensburg", "32 h, Monday to Thursday", "Figma, accessibility, page templates"],
          "Bernd Krüger" => ["Kiel", "40 h", "PRINCE2, MSP, data centres"], "Petra Lange" => ["Schleswig", "36 h", "PM², records management, tenders"],
          "Anke Petersen" => ["Kiel", "40 h", "Strategy, budgets"], "Jens Hansen" => ["Kiel", "40 h", "Service design, procurement"],
          "Maren Clausen" => ["Kiel", "40 h", "Infrastructure, SAFe, assurance"], "Sven Möller" => ["Kiel", "By contract", "Racks, power, networks"],
          "Marc Dubois" => ["Lyon", "Not planned", "Customer side"], "Hauke Jessen" => ["Kiel", "40 h", "Product management, WSJF, OpenProject"],
          "Jonas Weber" => ["Kiel", "40 h", "SAFe, facilitation, flow metrics"], "Nina Vogt" => ["Kiel", "32 h, Monday to Thursday", "Scrum, Kanban, team coaching"]
        }.freeze

        def seed_profiles(report)
          section = ::UserCustomFieldSection.order(:position).first&.id
          fields = ["Location", "Working time", "Skills"].map do |name|
            ::UserCustomField.find_by(name:) || ::UserCustomField.create!(name:, field_format: "string", custom_field_section_id: section, editable: true)
          end
          ::User.where("mail LIKE ?", "%@example.org").find_each do |user|
            values = PROFILES[user.name] || next
            fields.zip(values).each do |field, value|
              record = ::CustomValue.find_or_initialize_by(customized_type: "Principal", customized_id: user.id, custom_field_id: field.id)
              record.update!(value:) if record.value.blank?
            end
          end
          report << "Profiles: #{PROFILES.length}"
        end

        def seed_homes(report)
          ::User.where("mail LIKE ?", "%@example.org").find_each do |user|
            home, rate = HOMES[user.name]
            next unless home

            group = ::Group.find_by(lastname: home) || ::Group.create!(lastname: home)
            ::GroupUser.create!(group:, user:) unless ::GroupUser.exists?(group:, user:)
            next unless rate && defined?(::DefaultHourlyRate)

            ::DefaultHourlyRate.create!(user:, rate:, valid_from: Date.new(2026, 1, 1)) unless ::DefaultHourlyRate.exists?(user_id: user.id)
          end
          # The test account of this instance is no one on the boards.
          ::Member.where(principal: ::User.where(firstname: "Test", lastname: "User")).destroy_all
          report << "Home teams: #{HOMES.values.map(&:first).uniq.length}"
        end

        # OpHome's welcome from the administrator, unless an administrator wrote one already.
        # The administrator's welcome on Home (10 November 2026), as OpHome: who works here, how, and where to go.
        WELCOME_TITLE = "Welcome to OpenProject Schleswig-Holstein"
        OLD_WELCOME_TITLES = ["Welcome to Northwind Projects"].freeze
        WELCOME_TEXT = <<~TEXT.freeze
          **Welcome to the shared workspace of Digital Schleswig-Holstein and its partners.**

          Portfolios, programmes, release trains, teams and projects plan and track their work here, whether they work agile, classic or hybrid. Files, mail and meetings live in Nextcloud and are linked to the work items.

          What do you want to do?

          - [See all projects](/projects)
          - [Read the ways of working in the wiki](/wiki)
          - [Ask the service desk for help](/service_desk)
          - [Find a colleague or a team](/people)

          Log your hours by Friday 17:00. Questions? Write to Tom Achterberg, the administrator of this workspace.
        TEXT

        # Olivia's week as OpHome draws it, around the day the seed runs: her hours on Monday, and today's and
        # tomorrow's meetings (the Daily Scrum of Team Lyon, the ART sync, the demo preparation). Run it again on
        # another day for that day's week; what is there already is left alone. Needs Rails.
        HOME_HOURS = [["Rollout plan phase 2", 1.5, "Rollout plan phase 2 review with Marc Dubois"],
                      ["Prepare demo for Malmo Energi", 1.0, "Demo preparation, Malmo Energi"]].freeze
        HOME_MEETINGS = [[0, 10, 0, 0.25, "Daily Scrum", "Team Lyon"], [0, 14, 0, 1.0, "ART sync", "Workplace ART"],
                         [1, 11, 0, 1.0, "Demo preparation Malmo Energi", "Northwind rollout Lyon"]].freeze

        def seed_week(report, today: Date.today)
          if Setting.welcome_title.blank? || OLD_WELCOME_TITLES.include?(Setting.welcome_title) ||
             (Setting.welcome_title.start_with?("Welcome to OpenProject") && Setting.welcome_title != WELCOME_TITLE)
            Setting.welcome_title = WELCOME_TITLE
            Setting.welcome_text = WELCOME_TEXT
            Setting.welcome_on_homescreen = true if Setting.respond_to?(:welcome_on_homescreen=)
            report << "Home: the administrator's welcome"
          end
          olivia = ::User.find_by(login: "olivia.brandt")
          return unless olivia

          monday = Home.week(today).first
          activity = ::TimeEntryActivity.where(active: true).order(:position).first || ::TimeEntryActivity.first
          HOME_HOURS.each do |subject, hours, comment|
            wp = ::WorkPackage.find_by(subject:)
            next unless wp && activity && !::TimeEntry.exists?(user: olivia, entity: wp, spent_on: monday)

            ::TimeEntry.new(project: wp.project, user: olivia, logged_by: olivia, entity: wp, activity:, hours:, comments: comment,
                            spent_on: monday).save!(validate: false)
            report << "Home: #{hours} h of #{olivia.name} on #{monday}"
          end
          return unless defined?(::Meeting)

          HOME_MEETINGS.each do |offset, hour, minute, duration, title, project_name|
            project = ::Project.find_by(name: project_name)
            day = today + offset
            next unless project && !::Meeting.where(title:, project:, start_time: day.beginning_of_day..day.end_of_day).exists?

            ::Meeting.new(project:, author: olivia, title:, duration:, location: "Nextcloud Talk",
                          start_time: Time.zone.local(day.year, day.month, day.day, hour, minute)).save!(validate: false)
            report << "Home: #{title} on #{day}"
          end
        end

        # OpAllMeetings' coming week, from today on: [days ahead, hour, minute, hours, title, project, where, people, agenda items].
        VIDEO_CALL = "https://talk.example.org/northwind"
        WEEK_MEETINGS = [
          [1, 11, 0, 1.0, "Demo Malmo Energi", "Northwind rollout Lyon", VIDEO_CALL, 4, 4],
          [2, 11, 0, 1.5, "Release 16.5 scope review", "OpenProject core", "Room 3.02", 8, 5],
          [5, 14, 0, 1.0, "Rollout review Lyon, phase 2", "Northwind rollout Lyon", VIDEO_CALL, 6, 6],
          [6, 9, 30, 1.0, "Field survey debrief", "Netzausbau Nord", "Site office Husum", 5, 3],
          [7, 13, 0, 2.0, "Page templates workshop", "Digital Schleswig-Holstein", "Room 2.14", 6, 2],
          [9, 9, 0, 8.0, "Project lead training, day 1", "Project lead training Kassel", "Kassel", 12, 3]
        ].freeze
        AGENDA = ["Where we stand", "What changed since last time", "Decisions we need", "Risks and blockers", "Next steps", "Any other business"].freeze

        def seed_meetings(report, today: Date.today)
          olivia = ::User.find_by(login: "olivia.brandt") || (return report)
          WEEK_MEETINGS.each do |offset, hour, minute, duration, title, project_name, location, people, items|
            project = ::Project.find_by(name: project_name) || next
            day = today + offset
            next if ::Meeting.where(title:, project:).where(start_time: today.beginning_of_day..).exists?

            ::Meeting.new(project:, author: olivia, title:, duration:, location:,
                          start_time: Time.zone.local(day.year, day.month, day.day, hour, minute)).save!(validate: false)
            fill_meeting(::Meeting.where(title:, project:).order(:id).last, olivia, people, items)
          end
          ::Meeting.where(title: HOME_MEETINGS.map { |row| row[4] }).find_each { |meeting| fill_meeting(meeting, olivia, 4, 3) }
          report << "Meetings: the coming week"
        end

        def fill_meeting(meeting, author, people, items)
          if meeting.participants.empty?
            ::User.where(id: ::Member.where(project: meeting.project).select(:user_id)).active.limit(people).each do |user|
              ::MeetingParticipant.new(meeting:, user:, invited: true, attended: false).save!(validate: false)
            end
          end
          return if meeting.agenda_items.exists?

          section = meeting.sections.first || ::MeetingSection.new(meeting:, title: "Agenda", position: 1).tap { |s| s.save!(validate: false) }
          AGENDA.first(items).each_with_index do |title, index|
            ::MeetingAgendaItem.new(meeting:, meeting_section: section, title:, author:, position: index + 1, item_type: :simple).save!(validate: false)
          end
        end

        # OpWorkflows: Olivia builds workflows, as the role Workflow builder, without being an administrator.
        def seed_workflow_builder
          role = ::GlobalRole.find_or_create_by!(name: "Workflow builder")
          role.add_permission!(:manage_planniq_workflows) unless role.has_permission?(:manage_planniq_workflows)
          user = ::User.find_by(login: "olivia.brandt") or return
          member = ::Member.find_by(principal: user, project_id: nil) || ::Member.new(principal: user, project: nil)
          member.roles << role unless member.roles.include?(role)
          member.save!
        end

        def seed_workflows(report)
          before = ::Planniq::Workflow.count
          WorkflowsPage.seed_demo!
          seed_workflow_builder
          report << "Workflows: #{::Planniq::Workflow.count - before} made"
        end

        def seed_decisions(report)
          settings = DecidePages.seed!
          data = YAML.safe_load_file(File.join(ROOT, "decisions.yml"))
          made = 0
          find = ->(name) { name == "OpenProject Admin" ? (::User.find_by(login: "admin") || ::User.admin.first) : person(name) }
          data["decisions"].each do |row|
            project = ::Project.find_by(identifier: identifier(row["project"])) || next
            next if ::WorkPackage.exists?(project:, subject: row["subject"])

            project.enabled_module_names = project.enabled_module_names | ["work_package_tracking"]
            wp = sprint_item(project, nil, { "subject" => row["subject"], "type" => row["type"], "status" => "Waiting" })
            wp.update_columns(description: row["description"])
            phase = row["gate"] && ::Project::Phase.joins(:definition).find_by(project:, project_phase_definitions: { name: row["gate"] })
            DecidePages.chain!(wp, row["approvers"].filter_map { |n| find.call(n) }, phase:)
            (row["decided"] || []).each_with_index do |state, i|
              ::Planniq::Approval.where(work_package: wp, position: i + 1).update_all(state:, decided_at: Time.current - (2 - i).days)
            end
            wp.update_columns(status_id: ::Status.where(is_closed: true).order(:position).first.id) if row["decided"]&.all?("approved")
            made += 1
          end
          data["requests"].each do |row|
            project = ::Project.find_by(identifier: identifier(row["project"])) || next
            next if ::WorkPackage.joins(:type).exists?(project:, subject: row["subject"], types: { name: "Request" })

            project.enabled_module_names = project.enabled_module_names | ["work_package_tracking"]
            wp = sprint_item(project, nil, { "subject" => row["subject"], "type" => "Request", "status" => row["status"] })
            values = { settings["wsjf_value_field"] => row["value"], settings["wsjf_time_field"] => row["time"],
                       settings["wsjf_risk_field"] => row["risk"], settings["wsjf_size_field"] => row["size"] }
            values.each { |field, value| ::CustomValue.create!(customized: wp, custom_field_id: field, value: value.to_s) if value }
            DecidePages.chain!(wp, row["approvers"].filter_map { |n| find.call(n) }) if row["approvers"]
            made += 1
          end
          data["logs"].each do |row|
            project = ::Project.find_by(identifier: identifier(row["project"])) || next
            next if ::WorkPackage.exists?(project:, subject: row["subject"])

            wp = sprint_item(project, nil, { "subject" => row["subject"], "type" => row["type"], "status" => "In development", "assignee" => row["owner"] })
            { settings["probability_field"] => row["probability"], settings["impact_field"] => row["impact"] }.each do |field, value|
              ::CustomValue.create!(customized: wp, custom_field_id: field, value: value.to_s) if value
            end
            made += 1
          end
          report << "decisions, requests and logs: #{made} made"
        end

        # Shared dashboards of the twin's Reports (change reports). A dashboard with the name kept. Needs Rails.
        DASHBOARDS = [
          ["Workplace ART, PI 26.4", "Workplace ART", %w[cumulative_flow velocity pi_predictability burn_up created_resolved cycle_time status overdue]],
          ["Velocity of the Workplace ART", "Workplace ART", %w[velocity cumulative_flow burn_up]],
          ["Team Core velocity and flow", "Team Core", %w[velocity cumulative_flow]],
          ["Portfolio money", nil, %w[earned_value budget_burn cost_by_type]],
          ["Work across projects", nil, %w[created_resolved overdue status cumulative_flow]]
        ].freeze

        def seed_dashboards(report)
          made = DASHBOARDS.count do |name, project_name, keys|
            existing = ::Planniq::Dashboard.find_by(name:)
            # One nobody changed follows the list; a dashboard someone arranged stays theirs.
            existing.update!(layout: Reports.normalise(keys.map { |k| { "key" => k } })) if existing && existing.updated_at == existing.created_at
            next false if existing

            project = project_name && ::Project.find_by(identifier: identifier(project_name))
            ::Planniq::Dashboard.create!(name:, project:, shared: true, user: ::User.admin.first,
                                         layout: Reports.normalise(keys.map { |k| { "key" => k } }))
          end
          report << "dashboards: #{made} shared"
        end

        # The news of the twin's OpNews board (db/demo/news.yml), each with its illustration and its comments. A news
        # item that is there already, by title in its project, is kept.
        def seed_news(report, now: Time.current)
          YAML.safe_load_file(File.join(ROOT, "news.yml"))["news"].each do |row|
            project = ::Project.find_by(name: row["project"])
            author = person(row["author"])
            next report << "news skipped: #{row['title']}" unless project && author
            next report << "news kept: #{row['title']}" if ::News.exists?(project:, title: row["title"])

            project.enabled_module_names = project.enabled_module_names | ["news"]
            hour, minute = row["time"].to_s.split(":").map(&:to_i)
            at = (now.to_date - row["days_ago"].to_i).in_time_zone.change(hour:, min: minute)
            news = ::News.create!(project:, author:, title: row["title"], summary: row["summary"], description: row["summary"])
            news.update_columns(created_at: at, updated_at: at)
            attach_image(news, author, row)
            Array(row["comments"]).each_with_index do |c, i|
              (who = person(c["author"])) || next
              comment = news.comments.create!(author: who, comments: c["text"])
              comment.update_columns(created_at: at + ((i + 1) * 47).minutes)
            end
            report << "news: #{row['title']}"
          end
        end

        def attach_image(news, author, row)
          path = File.join(ROOT, "news", row["image"].to_s)
          return unless row["image"] && File.exist?(path)

          file = OpenProject::Files.create_uploaded_file(name: row["image"], content_type: "image/png", content: File.binread(path), binary: true)
          ::Attachment.create!(container: news, author:, file:, description: row["image_alt"])
        end

        private

        def pi_sprint(row)
          team = ::Project.find_by(identifier: identifier(row["team"])) || return
          team.enabled_module_names = team.enabled_module_names | %w[backlogs work_package_tracking]
          return if ::Sprint.exists?(project: team, name: row["name"])

          sprint = ::Sprint.new(name: row["name"], project: team, start_date: Date.parse(row["start"]), finish_date: Date.parse(row["finish"]),
                                status: row["status"])
          sprint.save!(validate: false)
          ::SprintGoal.create!(sprint:, project: team, text: row["goal"]) if row["goal"]
          ::Planniq::SprintNote.create!(sprint:, capacity: row["capacity"])
        end

        def pi_feature(row)
          team = ::Project.find_by(identifier: identifier(row["team"])) || return
          team.enabled_module_names = team.enabled_module_names | %w[backlogs work_package_tracking]
          due = Date.parse(row["due"])
          sprint = if row["sprint"] then ::Sprint.find_by(project: team, name: row["sprint"])
                   else ::Sprint.where(project: team).where(start_date: ..due, finish_date: due..).first
                   end
          wp = sprint_item(team, sprint, { "subject" => row["subject"], "type" => row["type"] || "Feature", "status" => "New", "points" => row["points"] })
          wp.update_columns(start_date: row["start"] && Date.parse(row["start"]), due_date: due, schedule_manually: true)
          wp
        end

        def sprint_item(project, sprint, item, closed_on: nil)
          type = work_type(item["type"] || "User story")
          link = ::Project.reflect_on_association(:project_types).klass
          link.find_or_create_by!(project_id: project.id, type_id: type.id)
          wp = ::WorkPackage.new(project:, subject: item["subject"], type:, status: work_status(item["status"]), author: ::User.system,
                                 assigned_to: item["assignee"] && person(item["assignee"]), priority: ::IssuePriority.default,
                                 story_points: item["points"], sprint:)
          wp.save!(validate: false)
          backdate(wp, closed_on) if closed_on
          wp
        end

        # A seeded item closed on a day in the past: its journals say so, the burndown reads them.
        def backdate(wp, date)
          at = date.to_time.change(hour: 16)
          ::Journal.where(journable: wp).update_all(created_at: at, updated_at: at)
          wp.update_columns(created_at: at, updated_at: at)
        end

        # The hours of the members in the running sprint, on its first item.
        def log_hours(project, sprint, members)
          activity = ::TimeEntryActivity.where(active: true).order(:position).first || ::TimeEntryActivity.first
          wp = sprint.work_packages.first
          return unless activity && wp

          members.each do |m|
            user = person(m["name"])
            next unless user && m["hours"]

            entry = ::TimeEntry.new(project:, user:, logged_by: user, entity: wp, activity:, hours: m["hours"], spent_on: sprint.start_date)
            entry.save!(validate: false)
          end
        rescue StandardError => e
          Rails.logger.warn("[openproject-planniq] demo hours not logged: #{e.class}: #{e.message}")
        end

        # The work items of the twin's Work items screens (db/demo/work_items_<organisation>.yml, change work-items):
        # types and statuses the twin uses are made when missing; an item that exists by subject in its project is
        # kept; an item of a project the fixture does not hold is skipped and counted in the report.
        def seed_work_items(organisation, report)
          path = File.join(ROOT, "work_items_#{organisation}.yml")
          return unless File.exist?(path)

          items = YAML.safe_load_file(path)["work_items"]
          made = {}
          skipped = Hash.new(0)
          items.each do |item|
            project = ::Project.find_by(identifier: identifier(item["project"]))
            next skipped[item["project"]] += 1 unless project

            wp = project.work_packages.find_by(subject: item["subject"]) || make_work_item(project, item, made)
            made[item["ref"]] = wp
          end
          report << "work items: #{made.size} in place" << skipped.map { |name, n| "work items skipped for #{name} (#{n}): no such project" }
          report.flatten!
        end

        def make_work_item(project, item, made)
          # A portfolio's goals live in the portfolio project, which OpenProject makes without work packages.
          project.enabled_module_names = project.enabled_module_names | ["work_package_tracking"] unless project.module_enabled?(:work_package_tracking)
          type = work_type(item["type"])
          link = ::Project.reflect_on_association(:project_types).klass
          link.find_or_create_by!(project_id: project.id, type_id: type.id)
          wp = ::WorkPackage.new(project:, subject: item["subject"], type:, status: work_status(item["status"]),
                                 author: ::User.system, assigned_to: person(item["assignee"]),
                                 priority: ::IssuePriority.find_by(name: item["priority"].to_s) || ::IssuePriority.default,
                                 due_date: item["due"] && Date.parse(item["due"].to_s), parent: made[item["parent"]])
          wp.save!(validate: false)
          wp
        end

        def work_type(name)
          ::Type.find_by(name:) || ::Type.create!(name:, position: ::Type.maximum(:position).to_i + 1, is_in_roadmap: true)
        end

        def work_status(name)
          ::Status.find_by(name:) || ::Status.create!(name:, is_closed: %w[Done Closed].include?(name), position: ::Status.maximum(:position).to_i + 1)
        end

        # The wiki pages of the twin (db/demo/wiki.yml): ways of working, the object guide and minutes. A page that
        # exists is kept; a page of a project the fixture does not hold is skipped and named in the report.
        def seed_wiki(data, report)
          pages = YAML.safe_load_file(File.join(ROOT, "wiki.yml"))["pages"]
          pages.each do |page|
            project = ::Project.find_by(identifier: identifier(page["project"]))
            next report << "no project for the wiki page #{page['title']} (#{page['project']})" unless project

            write_page(project, page["title"], File.read(File.join(ROOT, "wiki", page["file"])), page["parent"], report)
          end
          guide = File.read(File.join(ROOT, "wiki", GUIDE))
          data["portfolios"].map { |p| p["name"] }.concat(data["projects"].map { |p| p["name"] }).each do |name|
            project = ::Project.find_by(identifier: identifier(name))
            write_page(project, GUIDE_TITLE, guide, nil, report) if project
          end
        end

        def write_page(project, title, text, parent_title, report)
          project.enabled_module_names = (project.enabled_module_names | ["wiki"])
          wiki = project.wiki || ::Wiki.create!(project:, start_page: "Wiki")
          return if wiki.pages.exists?(title:)

          parent = parent_title && (wiki.pages.find_by(title: parent_title) ||
                                    ::WikiPage.create!(wiki:, title: parent_title, text: "", author: ::User.system))
          ::WikiPage.create!(wiki:, title:, text:, parent:, author: ::User.system)
          report << "wiki #{project.identifier}: #{title}"
        end

        def seed_rows(data, ids, settings, dg, report)
          plan(data).each do |row|
            project = ::Project.find_by(identifier: identifier(row["name"]))
            if project
              report << "kept #{project.identifier}"
            else
              project = create_project(row, ids, settings, dg)
              report << "made ##{project.id} #{project.identifier}"
            end
            ids[row["id"]] = project
          end
        end

        def refuse_unless_empty!
          # planniq:seed makes the service desk's own project; that one does not count as someone's data.
          others = ::Project.where.not(identifier: CORE_DEMO + [DeskPage::PROJECT]).count
          raise Refused, "This instance already holds #{others} projects. The demo seed is for an empty instance; run it with FORCE=1 to add it anyway." if others.positive?
        end

        def create_project(row, ids, settings, dg)
          kind = row["kind"] || row["level"]
          workspace_type = %w[portfolio program].include?(kind) ? kind : "project"
          project = ::Project.new(name: row["name"], identifier: identifier(row["name"]), workspace_type:,
                                  parent: ids[row["parent"]], public: false, active: true)
          project.id = row["id"] unless ::Project.exists?(row["id"])
          Attributes.assign(project, :level, kind, settings) unless %w[portfolio program].include?(kind)
          Attributes.assign(project, :way, row["way"], settings) if row["way"]
          project.status_code = row["status"] if ::Project.status_codes.key?(row["status"].to_s)
          project.status_explanation = explanation(row["note"]) if row["note"].present?
          # A portfolio's purpose, as its page shows it (change portfolios).
          project.description = row["purpose"] if row["purpose"].present?
          lead = person(row["lead"] || row["owner"])
          project.custom_field_values = { settings["lead_field"] => lead.id.to_s } if lead && settings["lead_field"]
          project.custom_field_values = { dg.id => dg_option(dg, row["dg"]).to_s } if dg && row["dg"]
          # The twin's data puts a project under a release train (#215); the rules refuse that, the demo keeps it.
          project.save(validate: true) || project.save!(validate: false)
          attach_types(project)
          staff(project, lead, row)
          progress(project, row["progress"]) if row["progress"]
          if row["finish"]
            finish(project, row["finish"])
            # The phases of its way of working over the year before its finish (change project-overview).
            last = Date.parse(row["finish"].to_s)
            LifeCycle.activate!(project, row["way"], start: last - 365, finish: last) if row["way"]
          end
          request!(project, row["lead"]) if row["status"] == "requested"
          project.update_columns(active: false) if row["status"] == "archived"
          project
        end

        # Gina's project (10 November 2026): a simple project in no portfolio, so it stands under Uncategorized on
        # Projects and Portfolios, holding only work items, like a task list. Made once.
        GINA = { name: "Gina's project", identifier: "ginas-project", lead: "Olivia Brandt",
                 note: "My own list: the team day in December",
                 tasks: [["Book the venue for the team day", "Closed", -6], ["Write the agenda", "In progress", 3],
                         ["Send the invitations", "New", 5], ["Order lunch for 24 people", "New", 12],
                         ["Plan the afternoon workshop", "New", 14], ["Collect feedback after the day", "New", 30]] }.freeze

        def seed_ginas_project(report, today: Date.today)
          return report if ::Project.exists?(identifier: GINA[:identifier])

          settings = Attributes.read
          lead = person(GINA[:lead])
          project = ::Project.new(name: GINA[:name], identifier: GINA[:identifier], workspace_type: "project", public: false, active: true)
          project.enabled_module_names = %w[work_package_tracking]
          Attributes.assign(project, :level, :simple_project, settings)
          Attributes.assign(project, :way, :task_list, settings)
          project.custom_field_values = { settings["lead_field"] => lead.id.to_s } if lead && settings["lead_field"]
          project.status_code = "on_track" if ::Project.status_codes.key?("on_track")
          project.status_explanation = GINA[:note]
          project.save!
          attach_types(project)
          add_member(project, lead, role("Project admin")) if lead
          type = ::Type.find_by(name: "Task") || ::Type.order(:position).first
          GINA[:tasks].each do |subject, status, days|
            wp = ::WorkPackage.new(project:, type:, subject:, author: lead || ::User.system, assigned_to: lead,
                                   status: ::Status.find_by(name: status) || ::Status.default, priority: ::IssuePriority.default,
                                   start_date: today + days - 2, due_date: today + days)
            wp.save!(validate: false)
          end
          report << "Gina's project: a simple project with #{GINA[:tasks].length} work items"
        end

        # Gina's project has Boards (10 November 2026): the Boards module and a status board, a column per status of
        # its work items, where a card is dragged to change its status. Made once.
        GINA_BOARD = "Task board"
        GINA_COLUMNS = ["New", "In progress", "Closed"].freeze

        def seed_ginas_board(report)
          project = ::Project.find_by(identifier: GINA[:identifier])
          return report unless project

          project.enabled_module_names = project.enabled_module_names | %w[board_view] unless project.module_enabled?(:board_view)
          return report if ::Boards::Grid.exists?(project:, name: GINA_BOARD)

          lead = person(GINA[:lead]) || ::User.admin.active.first
          statuses = GINA_COLUMNS.filter_map { |name| ::Status.find_by(name:) }
          statuses = [::Status.default] if statuses.empty?
          widgets = statuses.each_with_index.map do |status, index|
            filters = [{ status_id: { operator: "=", values: [status.id.to_s] } }]
            query = ::Query.new_default(project:, user: lead, name: status.name)
            query.public = true
            query.sort_criteria = [[:manual_sorting, "asc"], [:id, "asc"]]
            query.add_filter("status_id", "=", [status.id.to_s])
            query.save!(validate: false)
            ::Grids::Widget.new(start_row: 1, end_row: 2, start_column: index + 1, end_column: index + 2,
                                identifier: "work_package_query", options: { "queryId" => query.id.to_s, "filters" => filters })
          end
          board = ::Boards::Grid.new(project:, name: GINA_BOARD, row_count: 1, column_count: [widgets.length, 4].max,
                                     options: { "type" => "action", "attribute" => "status" })
          board.widgets = widgets
          board.save!(validate: false)
          report << "Gina's project: a status board with #{widgets.length} columns"
        end

        # The project menu of the twin's OpNav on every demo project: Activity under Communication, no Documents
        # (ADR 0021). Modules a seed step switched on stay on.
        def menu_modules(report)
          ::Project.find_each do |project|
            project.enabled_module_names = (project.enabled_module_names | ["activity"]) - ["documents"]
          end
          report << "project menus: Activity on, Documents off"
        end

        # Every work package type in the project, as OpenProject's own demo projects have.
        def attach_types(project)
          link = ::Project.reflect_on_association(:project_types).klass
          ::Type.ids.each { |type_id| link.find_or_create_by!(project_id: project.id, type_id:) }
          project.reload
        end

        # A person of the twin, made when missing, with a login from the name and an address at example.org.
        def person(name)
          return if name.blank?

          login = identifier(name).tr("-", ".")
          ::User.find_by(login:) || ::User.create!(login:, firstname: name.split.first, lastname: name.split.drop(1).join(" "),
                                                   mail: "#{login}@example.org", status: :active, language: "en",
                                                   password: "#{SecureRandom.base58(20)}aA1%")
        end

        def role(name)
          return ::ProjectRole.find_by(name: MEMBER_ROLE) if name.blank?

          ::ProjectRole.find_by(name:) || ::ProjectRole.create!(name:, permissions: ::ProjectRole.find_by(name: MEMBER_ROLE)&.permissions || [])
        end

        # The lead with their role, and other people of the organisation as members until the twin's count.
        def staff(project, lead, row)
          add_member(project, lead, role(row["role"])) if lead
          wanted = members_wanted(row["note"]) - (lead ? 1 : 0)
          # Only the twin's people: test users of the e2e suites have example.org addresses too.
          ::User.active.where("mail LIKE ?", "%@example.org").where.not("login LIKE ?", "thematiq-e2e%")
                .where.not(id: lead&.id).order(:id).limit([wanted, 0].max).each do |user|
            add_member(project, user, role(nil))
          end
        end

        def add_member(project, user, role)
          member = ::Member.find_by(project:, principal: user)
          return ::Member.create!(project:, principal: user, roles: [role]) unless member

          member.roles << role unless member.roles.include?(role)
        end

        # One root work package that carries the project's work, so planniq's list shows the twin's progress. It is
        # closed, so it stays out of the open work items (its hours still count for progress).
        def progress(project, percent)
          wp = ::WorkPackage.new(project:, subject: "Work of #{project.name}", type: ::Type.order(:position).first,
                                 status: ::Status.where(is_closed: true).order(:position).first || ::Status.default, author: ::User.system, priority: ::IssuePriority.default)
          wp.save!(validate: false)
          remaining = 100 - percent.to_i
          wp.update_columns(estimated_hours: 100, remaining_hours: remaining, done_ratio: percent, derived_estimated_hours: 100,
                            derived_remaining_hours: remaining, derived_done_ratio: percent)
        end

        def finish(project, date)
          ::Version.create!(project:, name: "Finish", effective_date: Date.parse(date.to_s), status: "open", sharing: "none")
        end

        # An open initiation request: the work package OpenProject's creation wizard keeps in the project's settings.
        def request!(project, requester)
          wp = ::WorkPackage.new(project:, subject: "Project initiation request: #{project.name}", type: ::Type.order(:position).first,
                                 status: ::Status.default || ::Status.first, author: person(requester) || ::User.system,
                                 priority: ::IssuePriority.default)
          wp.save!(validate: false)
          project.project_creation_wizard_artifact_work_package_id = wp.id if project.respond_to?(:project_creation_wizard_artifact_work_package_id=)
          project.save!(validate: false)
        end

        def dg_field(data)
          field = ::ProjectCustomField.find_by(name: DG_FIELD) ||
                  ::ProjectCustomField.create!(name: DG_FIELD, field_format: "list", is_for_all: true, is_required: false,
                                               multi_value: false, admin_only: false,
                                               project_custom_field_section: ::ProjectCustomFieldSection.find_by(id: Attributes.read["section"]))
          (data["portfolios"].map { |p| p["dg"] } + data["projects"].map { |p| p["dg"] }).compact.uniq.each_with_index do |value, index|
            field.custom_options.find_or_create_by!(value:) { |option| option.position = index + 1 }
          end
          field
        end

        def dg_option(field, value)
          field.custom_options.find_by(value:)&.id
        end

        # After rows with the twin's IDs, the next project gets an ID above all of them.
        def reset_sequence!
          ::Project.connection.execute("SELECT setval(pg_get_serial_sequence('projects', 'id'), (SELECT MAX(id) FROM projects))")
        end
      end
    end
  end
end
