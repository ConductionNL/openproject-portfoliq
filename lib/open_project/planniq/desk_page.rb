# frozen_string_literal: true

module OpenProject
  module Planniq
    # The service desk in the running OpenProject (change service-desk): requests are work items of the desk's types
    # in the Service desk project, each with a Planniq::DeskRequest that holds who asked, how, when its service level
    # is due, its votes and the work item that solves it. The portal files them; an idea goes to Intake as a Request.
    # The rules are in Desk. Needs Rails.
    module DeskPage
      PROJECT = "service-desk"

      class << self
        # The Service desk project with the desk's types. Safe to run again.
        def seed!
          project = ::Project.find_by(identifier: PROJECT) ||
                    ::Project.create!(name: "Service desk", identifier: PROJECT, public: false, workspace_type: "project",
                                      description: "Requests from citizens, departments and customers.")
          project.enabled_module_names = project.enabled_module_names | ["work_package_tracking"]
          link = ::Project.reflect_on_association(:project_types).klass
          Desk::KINDS.each_value do |k|
            type = ::Type.find_by(name: k[:type]) || ::Type.create!(name: k[:type], position: ::Type.maximum(:position).to_i + 1, is_in_roadmap: false)
            link.find_or_create_by!(project_id: project.id, type_id: type.id)
          end
          request = ::Type.find_by(name: "Request")
          link.find_or_create_by!(project_id: project.id, type_id: request.id) if request
          project
        end

        def project = ::Project.find_by(identifier: PROJECT)

        # Who works the desk: administrators and members of the Service desk project.
        def agent?(user) = user.admin? || (project && user.allowed_in_project?(:view_work_packages, project))

        # The requests with their SLA, queues and solving work: { rows:, counts:, insights: }.
        def load(user, queue: "open", filters: {}, now: Time.current)
          requests = ::Planniq::DeskRequest.includes(:requester, solved_by: :project, work_package: %i[type status priority assigned_to project]).to_a
          pending = ::Planniq::Approval.where(work_package_id: requests.map(&:work_package_id), state: "pending").distinct.pluck(:work_package_id)
          rows = requests.filter_map do |r|
            wp = r.work_package
            next if wp.status&.is_closed

            kind = Desk.kind_of(wp.type&.name) || "service"
            total = Desk.sla_hours(kind, wp.priority&.name)
            left = Desk.time_left(now.utc, r.due_at.utc)
            row = { request: r, wp:, kind:, left:, total:, state: Desk.sla_state(left, total), assignee_id: wp.assigned_to_id,
                    approval: pending.include?(wp.id), votes: r.votes }
            row.merge(queues: Desk.queues(row, user.id))
          end
          counts = Desk::QUEUES.to_h { |q| [q, rows.count { |r| r[:queues].include?(q) }] }
          shown = rows.select { |r| r[:queues].include?(queue) }
          shown = shown.select { |r| r[:kind] == filters[:kind] } if filters[:kind].present?
          shown = shown.select { |r| r[:wp].priority&.name == filters[:priority] } if filters[:priority].present?
          shown = shown.select { |r| r[:state].to_s == filters[:sla] } if filters[:sla].present?
          { rows: shown.sort_by { |r| [r[:left], -r[:wp].id] }, counts:, insights: insights(rows) }
        end

        # Files a request from the portal: a work item in the Service desk project and its desk request.
        def file!(user, kind:, subject:, description:, priority:, now: Time.current)
          kind = Desk::KINDS.key?(kind) ? kind : "question"
          type = ::Type.find_by!(name: Desk::KINDS[kind][:type])
          prio = ::IssuePriority.find_by(name: priority.to_s) || ::IssuePriority.default
          wp = ::WorkPackage.new(project: seed!, type:, subject:, description:, priority: prio, author: user,
                                 status: ::Status.find_by(name: "New") || ::Status.default)
          wp.save!(validate: false)
          ::Planniq::DeskRequest.create!(work_package: wp, requester: user, requester_name: user.name, channel: "portal",
                                         due_at: Desk.add_working_hours(now.utc, Desk.sla_hours(kind, prio.name)))
        end

        # The requests a person filed through the portal.
        def mine(user) = ::Planniq::DeskRequest.where(requester: user).includes(work_package: %i[status type]).order(created_at: :desc).limit(20).to_a

        # Links a request to the work item that solves it.
        def link!(request, solver)
          request.update!(solved_by: solver)
        end

        # An idea goes to Intake: a Request work item that the request is linked to.
        def to_intake!(request, user)
          wp = request.work_package
          type = ::Type.find_by!(name: "Request")
          intake = ::WorkPackage.new(project: wp.project, type:, subject: wp.subject, author: user, priority: wp.priority,
                                     status: ::Status.find_by(name: Decide::INTAKE.first) || ::Status.default,
                                     description: "From the service desk, SD-#{wp.id}, #{request.votes} votes.")
          intake.save!(validate: false)
          request.update!(solved_by: intake)
          intake
        end

        # The demo's due moments again from now (the e2e cleanup calls this so the SLA states stay as the twin has them).
        def reset_demo_due!(rows, now: Time.current)
          rows.each do |row|
            wp = ::WorkPackage.find_by(project: project, subject: row["subject"]) || next
            ::Planniq::DeskRequest.where(work_package: wp).update_all(due_at: Desk.due_from_left(now.utc, row["left"].to_f))
          end
        end

        private

        def insights(rows)
          ideas = rows.select { |r| r[:kind] == "idea" }
          [{ value: rows.count { |r| r[:state] == :breached }, key: :breached },
           { value: rows.count { |r| r[:assignee_id].nil? }, key: :unassigned },
           { value: ideas.length, key: :ideas, votes: ideas.sum { |r| r[:votes] } }]
        end
      end
    end
  end
end
