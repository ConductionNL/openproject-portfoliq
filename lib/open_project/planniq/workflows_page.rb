# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module OpenProject
  module Planniq
    # Workflows in the running OpenProject (change workflows): a work item that is made or changes starts the runs of
    # the workflows whose trigger fires; an approval step makes a chain of approvers (change decisions-intake) and the
    # run waits until it is decided; actions work on OpenProject, Element and Nextcloud, and a connector that is not
    # set up is skipped and logged. The engine is Flow. Needs Rails.
    module WorkflowsPage
      class << self
        def install!
          ::WorkPackage.include(Hooks) unless ::WorkPackage.include?(Hooks)
          ::Project.include(ProjectHooks) unless ::Project.include?(ProjectHooks)
        end

        # Who may build workflows: administrators, and whoever holds the global permission (the role Workflow builder).
        # The connectors stay with administrators, because they hold passwords.
        def builder?(user) = user.admin? || user.allowed_globally?(:manage_planniq_workflows)

        # A status set without callbacks (update_columns) still starts the workflows of that status.
        def status_reached(wp) = dispatch(wp, kind: :changed, status_changed: true)

        # Starts the runs a change of a work item triggers. A run does not start runs while it acts; the status it
        # sets does, afterwards, up to a few rounds deep so two workflows cannot ping-pong forever.
        def dispatch(wp, kind:, status_changed: false)
          return if Thread.current[:planniq_workflow_running] || Thread.current[:planniq_workflow_depth].to_i > 3

          event = { kind:, type: wp.type&.name, status: wp.status&.name, status_changed: }
          ::Planniq::Workflow.where(active: true).find_each do |workflow|
            next unless Flow.fires?(workflow.trigger, event)

            start(workflow, work_package: wp)
          end
        rescue StandardError => e
          Rails.logger.error("[openproject-planniq] Workflow dispatch: #{e.class}: #{e.message}")
        end

        # Starts the runs of a new project.
        def project_created(project)
          ::Planniq::Workflow.where(active: true).find_each do |workflow|
            start(workflow, project:) if Flow.fires?(workflow.trigger, { kind: :project_created })
          end
        rescue StandardError => e
          Rails.logger.error("[openproject-planniq] Workflow project: #{e.class}: #{e.message}")
        end

        # The daily round: runs that waited long enough go on, and the workflows on a date, a budget or the end of a
        # PI or sprint start. A workflow starts once per work item or project in a day, and a budget once in a month.
        def tick!(today: Date.current)
          ::Planniq::WorkflowRun.where(state: "waiting", wait_until: ..today).find_each { |run| step!(run) }
          ::Planniq::Workflow.where(active: true).find_each do |workflow|
            case workflow.trigger["event"]
            when "date_reached" then due_items(workflow, today).each { |wp| start_once(workflow, today, work_package: wp) }
            when "period_ends" then ended_projects(today).each { |project| start_once(workflow, today, project:) }
            when "budget_limit" then over_limit(workflow).each { |project| start_once(workflow, today.beginning_of_month, project:) }
            end
          end
        rescue StandardError => e
          Rails.logger.error("[openproject-planniq] Workflow round: #{e.class}: #{e.message}")
        end

        # What a workflow would do now, on the latest work item or project it fits, without doing any of it:
        # { target:, state:, log: }. An approval is taken as approved.
        def test_run(workflow)
          tries = samples(workflow).map do |wp, project|
            run = ::Planniq::WorkflowRun.new(workflow:, work_package: wp, project:, state: "running", path: [0], log: [])
            [wp, project, Flow.run(workflow.steps, DryAdapter.new(run))]
          end
          wp, project, out = tries.find { |(_, _, o)| o[:state] != :stopped } || tries.first
          { target: wp ? "#{OpenProject::Planniq::ItemKeys.of(wp.id)} #{wp.subject}" : project&.name, state: out[:state], log: out[:log] }
        end

        # Goes on with the runs that wait for a decision on this work item.
        def resume(wp)
          ::Planniq::WorkflowRun.where(work_package: wp, state: "waiting").find_each { |run| step!(run) }
        end

        def step!(run)
          Thread.current[:planniq_workflow_running] = true
          adapter = Adapter.new(run)
          out = Flow.run(run.workflow.steps, adapter, path: run.path)
          stamp = Time.current.iso8601
          entries = out[:log].map { |l| l.merge(at: stamp, note: l[:note].to_s) }
          # A waiting step that is logged again on resume is replaced, not repeated.
          log = run.log.reject { |l| l["outcome"] == "waiting" && entries.any? { |e| e[:step] == l["step"] } }
          run.update!(state: out[:state].to_s, path: out[:path], log: log + entries.map { |e| e.transform_keys(&:to_s) })
        ensure
          Thread.current[:planniq_workflow_running] = false
          after_status(run.work_package) if adapter&.status_changed
        end

        # Workflow ids with their number of runs, and the latest runs of one workflow.
        def runs_count = ::Planniq::WorkflowRun.group(:workflow_id).count

        def last_run(workflow) = ::Planniq::WorkflowRun.where(workflow:).maximum(:created_at)

        def runs(workflow, limit: 50)
          ::Planniq::WorkflowRun.where(workflow:).includes(work_package: :project).order(created_at: :desc).limit(limit).to_a
        end

        # The workflows of OpWorkflows, as W-1 to W-6, each with the runs the board counts.
        def seed_demo!
          ::Planniq::Workflow.where(name: E2E).destroy_all
          DEMO.each do |attrs|
            workflow = ::Planniq::Workflow.find_or_initialize_by(id: attrs[:id])
            workflow.assign_attributes(attrs.except(:id, :runs, :last))
            workflow.save!
            seed_runs(workflow, attrs[:runs].to_i, attrs[:last])
          end
          bump_sequence
        end

        # The workflows of the end-to-end scenario: an approved request gets a project folder in Nextcloud.
        def seed_e2e!
          ::Planniq::Workflow.find_or_create_by!(name: E2E.first) do |w|
            w.trigger = { "event" => "status_reached", "type" => "Request", "status" => "Approved" }
            w.steps = [{ "kind" => "action", "action" => "nextcloud_folder", "value" => "{id} {subject}" },
                       { "kind" => "action", "action" => "notify", "value" => "A project folder was made for {subject}." }]
          end
          ::Planniq::Workflow.find_or_create_by!(name: E2E.last) do |w|
            w.active = false
            w.trigger = { "event" => "status_reached", "type" => "Request", "status" => "Ready for decision" }
            w.steps = [{ "kind" => "condition", "field" => "priority", "value" => "High" },
                       { "kind" => "approval", "approvers" => ["admin"],
                         "approved" => [{ "kind" => "action", "action" => "post_element", "value" => "{subject} goes ahead." }],
                         "rejected" => [{ "kind" => "action", "action" => "create_work_item", "type" => "Task", "value" => "Rework the request {subject}" }] }]
          end
        end

        private

        def start(workflow, work_package: nil, project: nil)
          run = ::Planniq::WorkflowRun.create!(workflow:, work_package:, project: project || work_package&.project,
                                               state: "running", path: [0], log: [])
          step!(run)
        end

        def start_once(workflow, since, work_package: nil, project: nil)
          runs = ::Planniq::WorkflowRun.where(workflow:, created_at: since.beginning_of_day..)
          return if runs.exists?(work_package ? { work_package: } : { project: })

          start(workflow, work_package:, project:)
        end

        # The open work items of the trigger's type whose finish date has come.
        def due_items(workflow, today)
          items = ::WorkPackage.joins(:status).where(statuses: { is_closed: false }).where(due_date: ..today)
          type = workflow.trigger["type"].presence
          items = items.joins(:type).where(types: { name: type }) if type
          items.limit(200)
        end

        # The projects whose PI or sprint ends today.
        def ended_projects(today)
          ids = ::Planniq::ProgramIncrement.where(end_date: today).pluck(:project_id)
          ids += ::Sprint.where(finish_date: today).pluck(:project_id) if defined?(::Sprint)
          ::Project.where(id: ids.uniq).active
        end

        # The projects whose forecast passes the trigger's limit, in percent of their budget.
        def over_limit(workflow)
          limit = workflow.trigger["limit"].to_f
          limit = 100.0 unless limit.positive?
          ids = defined?(::Budget) ? ::Budget.distinct.pluck(:project_id) : []
          figures = MoneyPages.figures(ids)
          ::Project.where(id: ids).active.select do |project|
            n = figures[project.id]
            n[:budget].positive? && Money.forecast(n[:spent], n[:remaining], MoneyPages.rate) * 100 / n[:budget] >= limit
          end
        end

        # What a test run can try: the latest work items or projects a workflow can start on, as [work item, project].
        def samples(workflow)
          if %w[project_created budget_limit period_ends].include?(workflow.trigger["event"])
            return ::Project.active.order(created_at: :desc).limit(50).map { |project| [nil, project] }
          end

          items = ::WorkPackage.includes(:project).order(updated_at: :desc)
          type = workflow.trigger["type"].presence
          items = items.joins(:type).where(types: { name: type }) if type
          items.limit(50).map { |wp| [wp, wp.project] }
        end

        def seed_runs(workflow, count, last)
          return if count.zero? || ::Planniq::WorkflowRun.where(workflow:).exists?

          count.times do |i|
            at = last.in_time_zone.change(hour: 9) - (i * 5).days
            ::Planniq::WorkflowRun.create!(workflow:, state: "done", path: [workflow.steps.length], created_at: at, updated_at: at,
                                           log: [{ "step" => [0], "outcome" => "done", "note" => workflow.name, "at" => at.iso8601 }])
          end
        end

        def bump_sequence
          connection = ::Planniq::Workflow.connection
          connection.execute("SELECT setval(pg_get_serial_sequence('planniq_workflows', 'id'), (SELECT MAX(id) FROM planniq_workflows))")
        end

        def after_status(wp)
          return unless wp

          Thread.current[:planniq_workflow_depth] = Thread.current[:planniq_workflow_depth].to_i + 1
          status_reached(wp.reload)
        ensure
          Thread.current[:planniq_workflow_depth] = Thread.current[:planniq_workflow_depth].to_i - 1
        end
      end

      # Starts runs when a project is made, after it is committed.
      module ProjectHooks
        def self.included(base)
          base.after_commit :planniq_workflows_project, on: :create
        end

        private

        def planniq_workflows_project = WorkflowsPage.project_created(self)
      end

      # Starts runs when a work item is made or changes, after the change is committed.
      module Hooks
        def self.included(base)
          base.after_commit :planniq_workflows_created, on: :create
          base.after_commit :planniq_workflows_changed, on: :update
        end

        private

        def planniq_workflows_created = WorkflowsPage.dispatch(self, kind: :created)

        def planniq_workflows_changed
          WorkflowsPage.dispatch(self, kind: :changed, status_changed: saved_change_to_status_id?)
        end
      end

      # What the steps do in OpenProject.
      class Adapter
        attr_reader :status_changed

        def initialize(run)
          @run = run
          @wp = run.work_package
          @project = run.place
        end

        def check(step)
          case step["field"]
          when "label" then labels.any? { |label| Flow.one_of?(label, step["value"]) }
          when "way_of_working" then Flow.one_of?(way, step["value"])
          when "project" then Flow.one_of?(@project&.name, step["value"])
          when "field" then Flow.one_of?(field_value(step["name"]), step["value"])
          else @wp ? Flow.one_of?(item_value(step["field"]), step["value"]) : false
          end
        end

        def approve(step)
          return :rejected unless @wp

          steps = ::Planniq::Approval.where(work_package: @wp).order(:position).to_a
          if steps.empty?
            users = Array(step["approvers"]).flat_map { |a| people(a) }.uniq
            users = [::User.find_by(login: "admin") || ::User.admin.first] if users.empty?
            DecidePages.chain!(@wp, users)
            inform(step)
            return :pending
          end
          state = Decide.state(steps.map(&:to_rule))
          %i[approved rejected].include?(state) ? state : :pending
        end

        def act(step)
          return ["skipped", "no work item"] if @wp.nil? && %w[set_status set_field notify].include?(step["action"])
          return ["skipped", "no project"] if @project.nil?

          case step["action"]
          when "set_status" then set_status(step["value"])
          when "set_field" then set_field(step)
          when "create_work_item" then create_work_item(step)
          when "notify"
            note = fill(step["value"].presence || "The workflow #{@run.workflow.name} ran.")
            ::WorkPackages::UpdateService.new(user: author, model: @wp).call(journal_notes: note)
            ["done", note]
          when "post_news" then post_news(step)
          when "wait" then wait(step)
          when "post_element" then post_element(step)
          when "nextcloud_folder" then nextcloud_folder(step)
          else ["skipped", "unknown action"]
          end
        rescue StandardError => e
          ["failed", "#{e.class}: #{e.message}"]
        end

        private

        def author = ::User.find_by(login: "admin") || ::User.admin.first || ::User.system

        def fill(text)
          text.to_s.gsub("{subject}", @wp&.subject.to_s).gsub("{gate}", @wp&.subject.to_s).gsub("{id}", @wp&.id.to_s)
              .gsub("{project}", @project&.name.to_s)
        end

        def item_value(field)
          case field
          when "type" then @wp.type&.name
          when "status" then @wp.status&.name
          when "priority" then @wp.priority&.name
          end
        end

        def way
          key = Attributes.value_key(@project, :way)
          key && WaysOfWorking.way(key)&.label
        end

        # What a project is called: its level, its way of working and the two together, such as Scrum team.
        def labels
          kind = Hierarchy.label(Attributes.kind_of(@project))
          [kind, way, "#{way} #{kind.to_s.downcase}"].compact_blank
        end

        def field_value(name)
          holder = @wp || @project
          found = holder&.custom_field_values&.find { |v| v.custom_field.name == name.to_s }
          found && Array(found.value).join(", ")
        end

        # The people of a name: a login, a role in this project, or a group.
        def people(name)
          user = ::User.find_by(login: name)
          return [user] if user

          in_role = @project ? ::Member.where(project: @project).joins(:roles).where(roles: { name: }).filter_map { |m| m.principal if m.principal.is_a?(::User) } : []
          in_role.presence || Array(::Group.find_by(name:)&.users)
        end

        # Who else hears of an approval: they watch the work item.
        def inform(step)
          step["inform"].to_s.split(",").map(&:strip).flat_map { |name| people(name) }.uniq.each do |user|
            @wp.add_watcher(user) unless @wp.watched_by?(user)
          end
        end

        def set_status(name)
          status = ::Status.find_by(name:) || (return ["failed", "no status #{name}"])
          unless status.id == @wp.status_id
            @wp.update_columns(status_id: status.id, updated_at: Time.current)
            @status_changed = true
          end
          ["done", "status #{status.name}"]
        end

        def set_field(step)
          case step["field"]
          when "Status" then set_status(step["value"])
          when "Priority"
            priority = ::IssuePriority.find_by(name: step["value"]) || (return ["failed", "no priority #{step['value']}"])
            @wp.update_columns(priority_id: priority.id, updated_at: Time.current)
            ["done", "priority #{priority.name}"]
          when "Phase" then next_phase
          else set_custom_field(step)
          end
        end

        # Moves the project on, through the gate of the phase it is in.
        def next_phase
          phase = ::Project::Phase.where(project_id: @project.id, active: true).find { |p| p.start_date && p.finish_date && Date.current.between?(p.start_date, p.finish_date) }
          return ["skipped", "no phase runs now"] unless phase

          DecidePages.send(:through_gate!, phase)
          ["done", "through the gate of #{phase.name}"]
        end

        def set_custom_field(step)
          field = @wp.available_custom_fields.find { |f| f.name == step["field"] } || (return ["failed", "no field #{step['field']}"])
          result = ::WorkPackages::UpdateService.new(user: author, model: @wp).call("custom_field_#{field.id}": fill(step["value"]))
          result.success? ? ["done", "#{field.name} set"] : ["failed", result.errors.full_messages.to_sentence]
        end

        def create_work_item(step)
          type = ::Type.find_by(name: step["type"].presence || "Task") || ::Type.order(:position).first
          attrs = { project: @project, type:, subject: fill(step["value"]), description: "Made by the workflow #{@run.workflow.name}#{" from ##{@wp.id}" if @wp}." }
          attrs[:assigned_to] = assignee(step["assignee"]) if step["assignee"].present?
          attrs[:due_date] = Date.current + step["due"].to_i if step["due"].to_i.positive?
          result = ::WorkPackages::CreateService.new(user: author).call(**attrs.compact)
          result.success? ? ["done", "work item ##{result.result.id}"] : ["failed", result.errors.full_messages.to_sentence]
        end

        # The first of these people who can hold work items in this project.
        def assignee(name)
          allowed = ::Principal.possible_assignee(@project).pluck(:id)
          people(name).find { |user| allowed.include?(user.id) }
        end

        def post_news(step)
          news = ::News.create!(project: @project, author:, title: fill(step["title_news"].presence || step["value"]).truncate(60),
                                summary: "", description: fill(step["value"]))
          ["done", "news #{news.title}"]
        end

        # Waits the step's days; the daily round goes on when they have passed.
        def wait(step)
          if @run.wait_until.nil?
            @run.update!(wait_until: Date.current + step["days"].to_i.clamp(1, 365))
            return ["waiting", "until #{@run.wait_until}"]
          end
          return ["waiting", "until #{@run.wait_until}"] if @run.wait_until > Date.current

          @run.update!(wait_until: nil)
          ["done", "waited"]
        end

        def settings = Attributes.read

        # A message to the Element room in the plugin settings (element_url, element_room, element_token).
        def post_element(step)
          url, room, token = settings.values_at("element_url", "element_room", "element_token")
          return ["skipped", "Element is not linked"] if [url, room, token].any?(&:blank?)

          uri = URI.join(url, "/_matrix/client/v3/rooms/#{ERB::Util.url_encode(room)}/send/m.room.message/#{SecureRandom.hex(8)}")
          request = Net::HTTP::Put.new(uri, "Authorization" => "Bearer #{token}", "Content-Type" => "application/json")
          request.body = { msgtype: "m.text", body: fill(step["value"]) }.to_json
          response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: 10) { |h| h.request(request) }
          response.is_a?(Net::HTTPSuccess) ? ["done", "posted to Element"] : ["failed", "Element said #{response.code}"]
        end

        # A folder in Nextcloud over WebDAV, with the address, user and app password in the plugin settings
        # (nextcloud_url, nextcloud_user, nextcloud_password).
        def nextcloud_folder(step)
          url, user, password = settings.values_at("nextcloud_url", "nextcloud_user", "nextcloud_password")
          return ["skipped", "Nextcloud is not linked"] if [url, user, password].any?(&:blank?)

          name = fill(step["value"].presence || "{id} {subject}").tr("/", "-")
          uri = URI.join(url, "/remote.php/dav/files/#{ERB::Util.url_encode(user)}/#{ERB::Util.url_encode(name)}")
          request = Net::HTTPGenericRequest.new("MKCOL", false, true, uri.request_uri)
          request.basic_auth(user, password)
          response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: 10) { |h| h.request(request) }
          %w[201 405].include?(response.code) ? ["done", "folder #{name}"] : ["failed", "Nextcloud said #{response.code}"]
        end
      end

      # A test run: it reads what is there and changes nothing.
      class DryAdapter < Adapter
        def approve(_step) = :approved

        def act(step) = ["would", Flow.describe(step)]
      end

      E2E = ["Project folder for approved requests", "Second look at large requests"].freeze

      # W-1 to W-6 of OpWorkflows. W-1 runs on a milestone: this OpenProject has no type Gate.
      DEMO = [
        { id: 1, name: "Gate approval for PM² and PRINCE2 projects", active: true, draft: false, runs: 14, last: Date.new(2026, 10, 8),
          trigger: { "event" => "status_reached", "type" => "Milestone", "status" => "Ready for decision", "in" => "Projects with gates",
                     "title" => "Gate is ready for a decision", "text" => "A work item of type Milestone moves to Ready for decision" },
          steps: [{ "kind" => "condition", "field" => "way_of_working", "value" => "PM², PM²-Agile, Waterfall (PRINCE2)",
                    "title" => "Way of working is PM² or PRINCE2", "text" => "Project attribute Way of working, any project with gates" },
                  { "kind" => "approval", "approvers" => ["Project owner", "Executive"], "inform" => "Business manager, Project manager",
                    "within" => "5 working days, then remind daily", "shows" => "The gate, its documents and the decision log",
                    "title" => "Steering committee approves", "text" => "Project owner or executive decides, within 5 working days",
                    "approved" => [{ "kind" => "action", "action" => "set_field", "field" => "Phase", "value" => "The next phase of the project",
                                     "title" => "Start the next phase", "text" => "Set Phase to the next one, close the gate" },
                                   { "kind" => "action", "action" => "post_news", "title_news" => "Gate {gate} passed",
                                     "value" => "Decision and conditions are in the log of {project}.",
                                     "title" => "Post project news", "text" => "Gate passed, with the decision log" }],
                    "rejected" => [{ "kind" => "action", "action" => "create_work_item", "type" => "Task", "value" => "Rework the gate documents of {gate}",
                                     "assignee" => "Project manager", "due" => "14", "title" => "Task for the project manager",
                                     "text" => "Rework the gate documents, due in 14 days" },
                                   { "kind" => "action", "action" => "post_element", "value" => "Gate {gate} rejected.",
                                     "title" => "Notify in Element", "text" => "Message the project channel with the reason" }] }] },
        { id: 2, name: "New Scrum team gets a Ways of working page", active: true, draft: false, runs: 3, last: Date.new(2026, 9, 22),
          trigger: { "event" => "project_created", "in" => "When a project labelled Scrum team is created", "title" => "Project is created" },
          steps: [{ "kind" => "condition", "field" => "label", "value" => "Scrum team", "title" => "Project label is Scrum team" },
                  { "kind" => "action", "action" => "create_work_item", "type" => "Task", "value" => "Write the Ways of working page of {project}",
                    "title" => "Ways of working page" }] },
        { id: 3, name: "Budget alert at 100 % of forecast", active: true, draft: false, runs: 2, last: Date.new(2026, 10, 1),
          trigger: { "event" => "budget_limit", "limit" => "100", "in" => "Finances, every budget holder", "title" => "Budget passes 100 %" },
          steps: [{ "kind" => "action", "action" => "create_work_item", "type" => "Task", "value" => "Budget of {project} passes its forecast",
                    "assignee" => "Project manager", "title" => "Tell the budget holder" }] },
        { id: 4, name: "Nextcloud folder for every new project", active: true, draft: false, runs: 19, last: Date.new(2026, 10, 19),
          trigger: { "event" => "project_created", "in" => "All new projects", "title" => "Project is created" },
          steps: [{ "kind" => "action", "action" => "nextcloud_folder", "value" => "{project}", "title" => "Create the project folder" }] },
        { id: 5, name: "Feature done: tell the release train", active: false, draft: true,
          trigger: { "event" => "status_reached", "type" => "Feature", "status" => "Done", "in" => "Release trains and their Scrum teams",
                     "title" => "Feature is done" },
          steps: [{ "kind" => "action", "action" => "post_element", "value" => "{subject} is done.", "title" => "Tell the train" }] },
        { id: 6, name: "Reminder for overdue work items", active: false, draft: false,
          trigger: { "event" => "date_reached", "in" => "All projects, daily at 08:00", "title" => "Finish date has passed" },
          steps: [{ "kind" => "action", "action" => "notify", "value" => "{subject} is past its finish date.", "title" => "Remind on the work item" }] }
      ].freeze
    end
  end
end
