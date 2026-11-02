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
          return if ::WorkPackage.include?(Hooks)

          ::WorkPackage.include(Hooks)
        end

        # A status set without callbacks (update_columns) still starts the workflows of that status.
        def status_reached(wp) = dispatch(wp, kind: :changed, status_changed: true)

        # Starts the runs a change of a work item triggers. A run does not start runs while it acts; the status it
        # sets does, afterwards, up to a few rounds deep so two workflows cannot ping-pong forever.
        def dispatch(wp, kind:, status_changed: false)
          return if Thread.current[:planniq_workflow_running] || Thread.current[:planniq_workflow_depth].to_i > 3

          event = { kind:, type: wp.type&.name, status: wp.status&.name, status_changed: }
          ::Planniq::Workflow.where(active: true).find_each do |workflow|
            next unless Flow.fires?(workflow.trigger, event)

            run = ::Planniq::WorkflowRun.create!(workflow:, work_package: wp, state: "running", path: [0], log: [])
            step!(run)
          end
        rescue StandardError => e
          Rails.logger.error("[openproject-planniq] Workflow dispatch: #{e.class}: #{e.message}")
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

        def runs(workflow, limit: 50)
          ::Planniq::WorkflowRun.where(workflow:).includes(work_package: :project).order(created_at: :desc).limit(limit).to_a
        end

        # One demo workflow on the spec's scenario: an approved request gets a project folder in Nextcloud.
        def seed_demo!
          ::Planniq::Workflow.find_or_create_by!(name: "Project folder for approved requests") do |w|
            w.trigger = { "event" => "status_reached", "type" => "Request", "status" => "Approved" }
            w.steps = [{ "kind" => "action", "action" => "nextcloud_folder", "value" => "{id} {subject}" },
                       { "kind" => "action", "action" => "notify", "value" => "A project folder was made for {subject}." }]
          end
          ::Planniq::Workflow.find_or_create_by!(name: "Second look at large requests") do |w|
            w.active = false
            w.trigger = { "event" => "status_reached", "type" => "Request", "status" => "Ready for decision" }
            w.steps = [{ "kind" => "condition", "field" => "priority", "value" => "High" },
                       { "kind" => "approval", "approvers" => ["admin"],
                         "approved" => [{ "kind" => "action", "action" => "post_element", "value" => "{subject} goes ahead." }],
                         "rejected" => [{ "kind" => "action", "action" => "create_work_item", "type" => "Task", "value" => "Rework the request {subject}" }] }]
          end
        end

        private

        def after_status(wp)
          return unless wp

          Thread.current[:planniq_workflow_depth] = Thread.current[:planniq_workflow_depth].to_i + 1
          status_reached(wp.reload)
        ensure
          Thread.current[:planniq_workflow_depth] = Thread.current[:planniq_workflow_depth].to_i - 1
        end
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
        end

        def check(step)
          return false unless @wp

          actual = case step["field"]
                   when "type" then @wp.type&.name
                   when "project" then @wp.project&.name
                   when "status" then @wp.status&.name
                   when "priority" then @wp.priority&.name
                   end
          actual.to_s == step["value"].to_s
        end

        def approve(step)
          return :rejected unless @wp

          steps = ::Planniq::Approval.where(work_package: @wp).order(:position).to_a
          if steps.empty?
            users = Array(step["approvers"]).filter_map { |a| ::User.find_by(login: a) || ::User.find_by(id: a) }
            users = [::User.find_by(login: "admin") || ::User.admin.first] if users.empty?
            DecidePages.chain!(@wp, users)
            return :pending
          end
          state = Decide.state(steps.map(&:to_rule))
          %i[approved rejected].include?(state) ? state : :pending
        end

        def act(step)
          return ["skipped", "no work item"] unless @wp

          case step["action"]
          when "set_status"
            status = ::Status.find_by(name: step["value"]) || (return ["failed", "no status #{step['value']}"])
            unless status.id == @wp.status_id
              @wp.update_columns(status_id: status.id, updated_at: Time.current)
              @status_changed = true
            end
            ["done", "status #{status.name}"]
          when "create_work_item"
            type = ::Type.find_by(name: step["type"].presence || "Task") || ::Type.order(:position).first
            result = ::WorkPackages::CreateService.new(user: author).call(project: @wp.project, type:, subject: fill(step["value"]),
                                                                          description: "Made by the workflow #{@run.workflow.name} from ###{@wp.id}.")
            result.success? ? ["done", "work item ##{result.result.id}"] : ["failed", result.errors.full_messages.to_sentence]
          when "notify"
            note = fill(step["value"].presence || "The workflow #{@run.workflow.name} ran.")
            ::WorkPackages::UpdateService.new(user: author, model: @wp).call(journal_notes: note)
            ["done", note]
          when "post_element" then post_element(step)
          when "nextcloud_folder" then nextcloud_folder(step)
          else ["skipped", "unknown action"]
          end
        rescue StandardError => e
          ["failed", "#{e.class}: #{e.message}"]
        end

        private

        def author = ::User.find_by(login: "admin") || ::User.admin.first || ::User.system

        def fill(text) = text.to_s.gsub("{subject}", @wp.subject.to_s).gsub("{id}", @wp.id.to_s).gsub("{project}", @wp.project&.name.to_s)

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
    end
  end
end
