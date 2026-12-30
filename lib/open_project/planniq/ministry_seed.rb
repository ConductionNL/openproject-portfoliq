# frozen_string_literal: true

require "json"
require "date"
require "securerandom"

module OpenProject
  module Planniq
    # The Ministry of Digital Affairs on the demo instance (16 November 2026, design-system ADR 0039): its portfolio
    # Digital Sovereignty with its projects, release train and teams, their people, work items with the twin's keys,
    # sprints, dependencies, wikis, releases, budgets, meetings and Sophia Kovač's notifications. The data is
    # db/demo/ministry.json, the twin's registry (design-system screens-src/zuiddrecht/registry/op-registry-min.json)
    # copied as it is.
    #
    # `purge!` empties the instance first: every project with its work, every person but the ones kept (admin and the
    # e2e user tester) and planniq's own records. Configuration stays: types, statuses, roles, custom fields, settings.
    # The pure rules (dates, kinds, ways, points, wiki text) are plain Ruby; the rest needs Rails.
    module MinistrySeed
      PATH = File.expand_path("../../../db/demo/ministry.json", __dir__)
      KEEP = %w[admin tester].freeze
      ME = "Sophia Kovač"
      # The day the twin is drawn on: a date without a year is before it (next year) or after it (this year).
      BOARD_DAY = Date.new(2026, 11, 12)
      MONTHS = %w[Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec].freeze
      # planniq's tables that are configuration, not data: they stay.
      KEEP_TABLES = %w[planniq_custom_types].freeze
      LEVELS = { "Portfolio" => "portfolio", "Project" => "project", "Scrum team" => "scrum_team", "Release train" => "release_train",
                 "Solution train" => "solution_train", "Simple project" => "simple_project", "Subproject" => "subproject" }.freeze
      WAYS = { "Agifall" => "hybrid", "Waterfall" => "waterfall", "Kanban" => "kanban", "PM²" => "pm2", "Scrum" => "scrum",
               "SAFe" => "safe", "PM²-Agile" => "pm2agile", "PRINCE2" => "prince2", "Task list" => "task_list" }.freeze
      STATES = { "On track" => "on_track", "At risk" => "at_risk", "Off track" => "off_track", "Done" => "finished",
                 "Not started" => "not_started" }.freeze
      CLOSED = %w[Done Closed Decided Resolved].freeze
      SPRINT_STATES = { "Closed" => "completed", "Running" => "active", "In planning" => "in_planning" }.freeze
      LEAD_ROLES = { "portfolio" => "Portfolio manager", "release_train" => "Release train engineer", "scrum_team" => "Product owner" }.freeze
      TEAM_ROLES = [["Product owner", /\AProduct owner/i], ["Scrum master", /\AScrum master/i]].freeze
      NOTIFY = { "mention" => :mentioned, "assigned" => :assigned, "watching" => :watched, "calendar" => :date_alert_due_date }.freeze

      class << self
        def data = @data ||= JSON.parse(File.read(PATH))

        # ---- Plain rules ----

        # A date as the twin writes it: 2026-11-27, 26 Nov, 30 Sep 2027, or Dec 2027 (the last day of that month).
        def date(text, today: BOARD_DAY)
          text = text.to_s.strip
          return Date.parse(text) if text.match?(/\A\d{4}-\d\d-\d\d/)

          if (m = text.match(/\A(\d{1,2}) ([A-Z][a-z]{2})(?: (\d{4}))?\z/)) && MONTHS.include?(m[2])
            month = MONTHS.index(m[2]) + 1
            year = m[3] ? m[3].to_i : (month < 6 ? today.year + 1 : today.year)
            return Date.new(year, month, m[1].to_i)
          end
          if (m = text.match(/\A([A-Z][a-z]{2}) (\d{4})\z/)) && MONTHS.include?(m[1])
            return Date.new(m[2].to_i, MONTHS.index(m[1]) + 1, -1)
          end

          nil
        end

        # The twin's story points of an item: one of 1, 2, 3, 5, 8 from its key, as pts() in op-twin.js.
        def points(key)
          n = 7
          key.to_s.each_char { |c| n = ((n * 31) + c.ord) % 9973 }
          [1, 2, 3, 5, 8][n % 5]
        end

        def level(kind) = LEVELS[kind.to_s]
        def way(name) = WAYS[name.to_s]
        def state(name) = STATES[name.to_s]

        # Parents before children, in the registry's order otherwise.
        def ordered(rows, id: "id", parent: "parent")
          by = rows.to_h { |r| [r[id].to_s, r] }
          done = {}
          out = []
          visit = lambda do |row|
            next if done[row[id].to_s]

            done[row[id].to_s] = true
            up = row[parent] && by[row[parent].to_s]
            visit.(up) if up
            out << row
          end
          rows.each { |r| visit.(r) }
          out
        end

        def projects = ordered(data["projects"].values)
        def items = ordered(data["items"].values, id: "key")

        # Everyone the twin names: leads, assignees, team members, retro hosts and who wrote a notification.
        def people
          names = data["projects"].values.flat_map do |p|
            [p["lead"]] + Array(p["team"]).map(&:first) + Array(p["retros"]).map { |r| r["by"] }
          end
          names += data["items"].values.map { |i| i["assignee"] } + Array(data["notifications"]).map { |n| n["by"] }
          names.compact.map(&:strip).reject(&:empty?).uniq.sort
        end

        # The role a team member has on the team, from what the twin says they do.
        def team_role(text) = TEAM_ROLES.find { |_, re| text.to_s.match?(re) }&.first || "Member"

        # A wiki page of the twin as Markdown: paragraphs, headings, lists, tables, and a work item as its link.
        def markdown(blocks, wp_ids = {})
          Array(blocks).map do |kind, *rest|
            case kind
            when "p" then rest.first.to_s
            when "h" then "## #{rest.first}"
            when "ul" then Array(rest.first).map { |line| "- #{line}" }.join("\n")
            when "table"
              head, rows = rest
              ["| #{head.join(' | ')} |", "| #{head.map { '---' }.join(' | ')} |", *Array(rows).map { |r| "| #{r.join(' | ')} |" }].join("\n")
            when "wi"
              key = rest.first.to_s
              wp_ids[key] ? "- #{key}: ##{wp_ids[key]}" : "- #{key}"
            end
          end.compact.join("\n\n")
        end

        # ---- Purge (Rails) ----

        def purge!(report = [], keep: KEEP)
          admin = ::User.where(login: keep).find_by(admin: true) || ::User.admin.active.first
          roots = ::Project.where(parent_id: nil).to_a
          roots.each do |project|
            result = ::Projects::DeleteService.new(user: admin, model: project).call
            next if result.success?

            ([project] + project.descendants.to_a).reverse_each { |p| p.reload.destroy rescue nil } # rubocop:disable Style/RescueModifier
          end
          report << "Purge: #{roots.length} project trees deleted, #{::Project.count} left"
          gone = ::Principal.where(type: %w[User Group PlaceholderUser]).to_a.reject { |p| keep.include?(p.login) }
          gone.each { |principal| ::Principals::DeleteJob.perform_now(principal) }
          report << "Purge: #{gone.length} people and groups deleted, kept #{keep.join(' and ')}"
          connection = ::ActiveRecord::Base.connection
          tables = connection.tables.grep(/\Aplanniq_/) - KEEP_TABLES
          connection.execute("TRUNCATE #{tables.join(', ')} RESTART IDENTITY CASCADE") if tables.any?
          ::Notification.delete_all
          report << "Purge: #{tables.length} planniq tables emptied"
          report
        end

        # ---- Seed (Rails) ----

        def run!(purge: false)
          report = []
          purge!(report) if purge
          ::Project.transaction do
            settings = Attributes.seed!
            seed_people(report)
            dg = dg_field
            ids = seed_projects(settings, dg, report)
            wps = seed_items(ids, report)
            seed_sprints(ids, wps, report)
            seed_relations(wps, report)
            seed_wikis(ids, wps, report)
            seed_releases(ids, report)
            seed_budgets(ids, report)
            seed_deploys(ids, report)
            seed_meetings(ids, wps, report)
            seed_me(wps, report)
            seed_settings(report)
            Demo.seed_colours(report)
          end
          Demo.send(:reset_sequence!)
          DemoClock.stamp! if defined?(DemoClock) && DemoClock.respond_to?(:stamp!)
          report
        end

        def person(name) = Demo.send(:person, name)
        def role(name) = Demo.send(:role, name)
        def add_member(project, user, role) = user && Demo.send(:add_member, project, user, role)

        def seed_people(report)
          field = job_title_field
          titles = data["projects"].values.flat_map { |p| Array(p["team"]) }.to_h
          made = people.map do |name|
            user = person(name)
            user.update_columns(created_at: Date.today - 365)
            if field && titles[name]
              value = ::CustomValue.find_or_initialize_by(customized_type: "Principal", customized_id: user.id, custom_field_id: field.id)
              value.update!(value: titles[name]) if value.value.blank?
            end
            user
          end
          report << "People: #{made.length}"
        end

        def job_title_field
          ::UserCustomField.find_by(semantic_key: "job_title") || ::UserCustomField.find_by(name: "Job title")
        rescue StandardError
          nil
        end

        # The DG field holds the ministry's departments, nothing else.
        def dg_field
          field = ::ProjectCustomField.find_by(name: Demo::DG_FIELD) ||
                  ::ProjectCustomField.create!(name: Demo::DG_FIELD, field_format: "list", is_for_all: true, is_required: false,
                                               multi_value: false, admin_only: false,
                                               project_custom_field_section: ::ProjectCustomFieldSection.find_by(id: Attributes.read["section"]))
          wanted = Array(data["departments"]).map { |d| d["name"] }
          field.custom_options.where.not(value: wanted).destroy_all
          wanted.each_with_index { |value, i| field.custom_options.find_or_create_by!(value:) { |o| o.position = i + 1 } }
          field
        end

        def seed_projects(settings, dg, report)
          ids = {}
          projects.each do |row|
            kind = level(row["kind"]) || "project"
            project = ::Project.new(name: row["name"], identifier: Demo.identifier(row["name"]),
                                    workspace_type: kind == "portfolio" ? "portfolio" : "project",
                                    parent: ids[row["parent"]], public: false, active: true, description: row["desc"].to_s)
            project.id = row["id"] unless ::Project.exists?(row["id"])
            Attributes.assign(project, :level, kind, settings) unless kind == "portfolio"
            Attributes.assign(project, :way, way(row["way"]), settings) if way(row["way"])
            project.status_code = state(row["status"]) if state(row["status"]) && ::Project.status_codes.key?(state(row["status"]))
            project.status_explanation = row["desc"].to_s
            lead = person(row["lead"])
            project.custom_field_values = { settings["lead_field"] => lead.id.to_s } if lead && settings["lead_field"]
            option = row["dg"] && dg.custom_options.find_by(value: row["dg"])
            project.custom_field_values = { dg.id => option.id.to_s } if option
            project.save(validate: true) || project.save!(validate: false)
            project.enabled_module_names = (project.enabled_module_names |
                                            %w[work_package_tracking wiki activity news meetings time_tracking costs budgets board_view]) - %w[documents]
            project.enabled_module_names = project.enabled_module_names | %w[backlogs] if row["sprints"]
            Demo.send(:attach_types, project)
            add_member(project, lead, role(row["lead_role"] || LEAD_ROLES[kind] || "Project manager"))
            Array(row["team"]).each { |name, does| add_member(project, person(name), role(team_role(does))) }
            ids[row["id"]] = project
          end
          # Whoever has work in a project is a member of it.
          data["items"].each_value do |item|
            project = ids[item["project"]]
            add_member(project, person(item["assignee"]), role(nil)) if project && item["assignee"]
          end
          # Sophia Kovač leads the portfolio and the twin shows her every project of it.
          me = person(ME)
          ids.each_value { |project| add_member(project, me, role(nil)) }
          report << "Projects: #{ids.length}"
          ids
        end

        def seed_items(ids, report)
          wps = {}
          made_types = {}
          items.each do |item|
            project = ids[item["project"]] or next
            type = made_types[item["type"]] ||= Demo.send(:work_type, item["type"])
            ::Project.reflect_on_association(:project_types).klass.find_or_create_by!(project_id: project.id, type_id: type.id)
            due = date(item["due"])
            start = date(item["start"])
            wp = ::WorkPackage.new(project:, subject: item["title"], type:, status: status(item["column"] == "On hold" ? "On hold" : item["status"]),
                                   author: person(item["assignee"]) || ::User.system, assigned_to: person(item["assignee"]),
                                   priority: ::IssuePriority.find_by(name: item["priority"].to_s) || ::IssuePriority.default,
                                   description: item["desc"].to_s, due_date: due, start_date: start && due && start <= due ? start : nil,
                                   parent: wps[item["parent"]])
            wp.save!(validate: false)
            if item["created"]
              at = Time.zone.parse(item["created"])
              wp.update_columns(created_at: at, updated_at: at)
            end
            key!(wp, item["key"])
            # Done before today: closed on its due day, so burndown, flow and history read it as the twin draws it.
            Demo.send(:backdate, wp, due) if wp.status&.is_closed && due && due < Date.today
            wps[item["key"]] = wp
          end
          report << "Work items: #{wps.length}"
          wps
        end

        def status(name)
          ::Status.find_by(name:) || ::Status.create!(name:, is_closed: CLOSED.include?(name), position: ::Status.maximum(:position).to_i + 1)
        end

        # The twin's key on the work item (G-1, KR-2, US-12), in place of the one planniq counted.
        def key!(wp, key)
          m = key.to_s.match(/\A([A-Z]+)-(\d+)\z/) or return
          record = ::Planniq::ItemKey.find_or_initialize_by(work_package_id: wp.id)
          record.update!(prefix: m[1], number: m[2].to_i, head: nil, scope: "", key: key)
        end

        # A Scrum team's sprints with their goals and what was planned and done; a staged project's stages. Items of
        # a sprint get the twin's points. Kanban teams flow without sprints.
        def seed_sprints(ids, wps, report)
          sprints = 0
          stages = 0
          pis = 0
          data["projects"].each_value do |row|
            project = ids[row["id"]] or next
            next unless row["sprints"]

            if row["cadence"] == "stages"
              row["sprints"].each_with_index do |(name, a, z, st), i|
                ::Planniq::Stage.create!(project:, position: i + 1, name:, starts_on: date(a), ends_on: date(z),
                                         closed_on: st == "Closed" ? date(z) : nil)
                stages += 1
              end
              next
            end
            next if row["cadence"] == "kanban"
            next pis += pi(project, row["sprints"]) if row["cadence"] == "iterations"

            made = {}
            Array(row["sprintHistory"]).each do |name, a, z, planned, _done, met, goal, _carried|
              made[name] ||= sprint(project, name, a, z, "Closed", goal, met:, capacity: planned)
            end
            row["sprints"].each do |name, a, z, st|
              made[name] ||= sprint(project, name, a, z, st, (row["goals"] || {})[name], capacity: row["velocity"])
            end
            sprints += made.length
            data["items"].each_value do |item|
              next unless item["project"] == row["id"] && (sprint = made[item["sprint"]]) && (wp = wps[item["key"]])

              wp.update_columns(sprint_id: sprint.id, story_points: points(item["key"]))
            end
          end
          report << "Sprints: #{sprints}, stages: #{stages}, program increments: #{pis}"
        end

        # A release train's iterations are its program increment: the iterations of two weeks, then the IP iteration.
        # Its name is the twin's (PI 26.4, the pilot).
        def pi(project, rows)
          work = rows.reject { |name, *| name == "IP" }
          ip = rows.find { |name, *| name == "IP" }
          start = date(work.first[1])
          weeks = ((date(work.first[2]) - start + 3) / 7).round
          ip_weeks = ip ? ((date(ip[2]) - date(ip[1]) + 3) / 7).round : 0
          ::Planniq::ProgramIncrement.create!(project:, name: "PI 26.4", start_date: start, iterations: work.length, weeks:, ip_weeks:)
          1
        end

        def sprint(project, name, start, finish, state, goal, met: nil, capacity: nil)
          s = ::Sprint.new(name:, project:, start_date: date(start), finish_date: date(finish), status: SPRINT_STATES.fetch(state, "in_planning"))
          s.save!(validate: false)
          ::SprintGoal.create!(sprint: s, project:, text: goal) if goal.present?
          ::Planniq::SprintNote.create!(sprint: s, capacity:, goal_met: met.nil? ? nil : met == "Met", goal_partly: met == "Partly met")
          s
        end

        # The registry's dependencies: the work item that needs another follows it, with the note and date on it.
        def seed_relations(wps, report)
          made = Array(data["deps"]).count do |dep|
            need = wps[dep["need"]]
            from = wps[dep["from"]]
            next false unless need && from && need != from

            ::Relation.new(from: need, to: from, relation_type: "follows",
                           description: [dep["note"], ("by #{dep['by']}" if dep["by"]), dep["state"]].compact.join(" · ")).save(validate: false)
          end
          report << "Dependencies: #{made}"
        end

        def seed_wikis(ids, wps, report)
          ids_by_key = wps.transform_values(&:id)
          pages = 0
          data["projects"].each_value do |row|
            project = ids[row["id"]] or next
            Array(row["wiki"]).each do |title, blocks|
              Demo.send(:write_page, project, title, markdown(blocks, ids_by_key), nil, [])
              pages += 1
            end
            # The first page is where Wiki opens.
            first = Array(row["wiki"]).first
            project.wiki&.update_columns(start_page: first[0]) if first
          end
          report << "Wiki pages: #{pages}"
        end

        # A release is a version of its project with its date; a released one is closed.
        def seed_releases(ids, report)
          made = Array(data.dig("delivery", "releases")).count do |name, _kind, pid, day, *_rest, state|
            project = ids[pid] or next false
            ::Version.create!(project:, name:, effective_date: date(day), status: state == "Released" ? "closed" : "open", sharing: "none")
          end
          report << "Releases: #{made}"
        end

        # The 2026 budgets of Finances, in thousands of euros: the budget, what is spent as hours logged, and the
        # remaining hours that make the forecast.
        def seed_budgets(ids, report)
          activity = ::TimeEntryActivity.where(active: true).order(:position).first || ::TimeEntryActivity.first
          rate = Money::DEFAULT_RATE.to_f
          made = Array(data["finance"]).count do |pid, (fund, budget, spent, forecast, why)|
            project = ids[pid.to_i] or next false
            lead = ::User.find_by(id: Attributes.lead_id(project)) || ::User.admin.first
            ::Budget.create!(project:, subject: "Budget #{project.name} 2026", description: [fund, why.presence].compact.join(". "),
                             author: lead, fixed_date: Date.new(2026, 1, 1), base_amount: budget.to_f * 1000)
            work = Demo.send(:sprint_item, project, nil, { "subject" => "Work of #{project.name}, remaining", "type" => "Task", "status" => "In progress" })
            ::Planniq::ItemKey.where(work_package_id: work.id).delete_all
            remaining = (((forecast.to_f - spent.to_f) * 1000) / rate).round
            work.update_columns(estimated_hours: remaining, remaining_hours: remaining)
            ::TimeEntry.new(project:, user: lead, logged_by: lead, entity: work, activity:, hours: ((spent.to_f * 1000) / rate).round(1),
                            spent_on: Date.today - 7).save!(validate: false)
          end
          report << "Budgets: #{made}"
        end

        # What runs in production per team (Delivery overview) and what waits in acceptance (the releases).
        def seed_deploys(ids, report)
          made = 0
          (data.dig("delivery", "ov") || {}).each do |pid, row|
            project = ids[pid.to_i] or next
            version = row[6].to_s
            next if version.empty? || version.match?(/None|pilot/i)

            ::Planniq::Deploy.create!(project:, version:, environment: "production", state: "done")
            made += 1
          end
          Array(data.dig("delivery", "releases")).each do |_name, _kind, pid, _day, _pct, _done, _tests, where, _state|
            project = ids[pid] or next
            m = where.to_s.match(/\AAcceptance: (.+)\z/) or next
            ::Planniq::Deploy.create!(project:, version: m[1], environment: "acceptance", state: "done")
            made += 1
          end
          report << "Deploys: #{made}"
        end

        # The teams' meetings as the twin's Meetings has them: refinement (replenishment for a Kanban team) once a
        # week at the team's slot, and planning, review and retrospective of each sprint to come; the retrospectives
        # that were held, with where and when.
        SLOTS = [[3, "09:30"], [3, "11:30"], [2, "10:00"], [4, "10:00"], [2, "13:30"], [4, "13:30"], [3, "14:00"], [2, "15:30"]].freeze

        def seed_meetings(ids, wps, report, today: Date.today)
          teams = data["projects"].values.select { |p| p["kind"].to_s.match?(/team/i) }.sort_by { |p| p["id"] }
          made = 0
          teams.each_with_index do |row, i|
            project = ids[row["id"]] or next
            author = person(row["lead"]) || ::User.admin.first
            kanban = row["way"].to_s.include?("Kanban")
            day, time = SLOTS[i % SLOTS.length]
            (today..(today + 27)).select { |d| d.wday == day }.each do |d|
              made += meeting(project, author, kanban ? "Replenishment" : "Backlog refinement", d, time, kanban ? 45 : 60, "Video call")
            end
            Array(row["sprints"]).each do |name, a, z, st|
              next if st == "Closed" || a.to_s.empty? || kanban

              made += meeting(project, author, "Sprint planning, #{name}", date(a), "09:30", 90, "Room 1.08") if st != "Running" && date(a) >= today
              next if date(z) < today

              made += meeting(project, author, "Sprint review, #{name}", date(z), "14:00", 60, "Video call")
              made += meeting(project, author, "Retrospective, #{name}", date(z), "15:30", 60, "Room 1.08")
            end
            Array(row["retros"]).each do |r|
              made += meeting(project, person(r["by"]) || author, "Retrospective, #{r['for']}", date(r["date"]), r["time"], 60, r["place"])
            end
          end
          report << "Meetings: #{made}"
        end

        def meeting(project, author, title, day, time, minutes, place)
          return 0 unless day

          hour, minute = time.to_s.split(":").map(&:to_i)
          m = ::Meeting.new(project:, author:, title:, duration: minutes / 60.0, location: place,
                            start_time: Time.zone.local(day.year, day.month, day.day, hour, minute))
          m.save!(validate: false)
          ::User.where(id: ::Member.where(project:).select(:user_id)).active.limit(8).each do |user|
            ::MeetingParticipant.new(meeting: m, user:, invited: true, attended: day < Date.today).save!(validate: false)
          end
          1
        rescue StandardError => e
          Rails.logger.warn("[openproject-planniq] ministry meeting #{title}: #{e.class}: #{e.message}")
          0
        end

        # The instance speaks for the ministry: its name in the top bar and on the sign-in page, and a welcome that
        # names what is in it and links to it.
        ORGANISATION = "Ministry of Digital Affairs"

        def seed_settings(report)
          portfolio = data["projects"].values.find { |p| p["kind"] == "Portfolio" }
          ::Setting.welcome_title = "Welcome to OpenProject, #{ORGANISATION}"
          ::Setting.welcome_text = <<~TEXT
            **The workspace of the #{ORGANISATION}: the portfolio #{portfolio['name']}, its projects, its release train and its teams.**

            - [See all projects](/projects)
            - [Open #{portfolio['name']}](/projects/#{Demo.identifier(portfolio['name'])})
            - [Find a colleague or a team](/people)
          TEXT
          if ::Setting.respond_to?(:plugin_openproject_thematiq)
            theme = ::Setting.plugin_openproject_thematiq.to_h.dup
            theme[theme.key?(:organisation) ? :organisation : "organisation"] = ORGANISATION
            ::Setting.plugin_openproject_thematiq = theme
          end
          report << "Settings: the welcome and the organisation name are the ministry's"
        end

        # Sophia Kovač, whom the twin is drawn for: what she watches, her notifications, and Home's widgets.
        def seed_me(wps, report)
          me = person(ME) or return
          Array(data["watching"]).each { |key| (wp = wps[key]) && ::Watcher.find_or_create_by!(watchable: wp, user: me) }
          made = Array(data["notifications"]).count do |n|
            wp = wps[n["item"]]
            reason = NOTIFY[n["reason"]]
            actor = person(n["by"])
            next false unless wp && reason && wp.last_journal

            journal = wp.last_journal
            journal.update_columns(notes: n["text"].to_s.delete_prefix('"').delete_suffix('"'), user_id: actor&.id || journal.user_id) if reason == :mentioned
            at = Time.zone.parse("#{n['day']} #{n['time']}") rescue Time.current # rubocop:disable Style/RescueModifier
            note = ::Notification.create!(recipient: me, actor:, resource: wp, journal:, reason:, read_ian: n["read"] ? true : false)
            note.update_columns(created_at: at)
            true
          end
          # She can sign in when the seed is given a password for her (MINISTRY_PASSWORD), as the twin signs in as her.
          if ENV["MINISTRY_PASSWORD"].present?
            me.password = me.password_confirmation = ENV["MINISTRY_PASSWORD"]
            me.force_password_change = false
            me.save!(validate: false)
          end
          ::Planniq::HomeLayout.find_or_create_by!(user_id: me.id) { |h| h.layout = Home.default_layout(:member); h.simple = false }
          report << "#{ME}: #{data['watching'].to_a.length} watched, #{made} notifications"
        end
      end
    end
  end
end
