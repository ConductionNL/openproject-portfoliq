# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Resource management (change resources): people with their capacity and allocations per week, open roles, work
    # nobody is staffed on, a person's own availability, and the fit of a new allocation. The rules are in Resources.
    # Needs Rails.
    module ResourcesPage
      UNSTAFFED = 12

      class << self
        def allowed?(user) = user.admin? || user.allowed_in_any_project?(:view_members)

        # The people of the projects the person can see, with their weeks.
        def load(user, from: Date.today)
          weeks = Resources.weeks(from)
          project_ids = ::Project.visible(user).active.ids
          allocations = ::Planniq::Allocation.where(project_id: project_ids).includes(:project, :work_package, :principal).to_a
          people_ids = (allocations.map(&:principal_id) + ::Member.where(project_id: project_ids).pluck(:user_id)).uniq
          users = ::User.active.where(id: people_ids).order(:firstname, :lastname).to_a
          placeholders = defined?(::PlaceholderUser) ? ::PlaceholderUser.where(id: allocations.map(&:principal_id)).to_a : []
          availability = ::Planniq::Availability.where(user_id: users.map(&:id)).index_by(&:user_id)
          time_off = ::Planniq::TimeOff.where(user_id: users.map(&:id)).where(to_date: weeks.first..).to_a.group_by(&:user_id)
          people = users.filter_map do |u|
            mine = allocations.select { |a| a.principal_id == u.id }
            next if mine.empty? && !availability[u.id]

            row(u, mine, availability[u.id], time_off[u.id] || [], weeks)
          end
          roles = placeholders.map do |p|
            mine = allocations.select { |a| a.principal_id == p.id }
            { principal: p, allocations: mine, hours: mine.sum { |a| a.hours.to_f }, projects: mine.map(&:project).uniq }
          end
          { weeks:, people:, roles:, unstaffed: unstaffed(user, project_ids),
            over: people.count { |p| p[:weeks].any? { |w| w[:over] } } }
        end

        # The Scrum and Kanban teams among the visible projects, each with its members' load in the two weeks from week
        # start: [{ project:, members: [{ user:, allocated:, capacity: }], allocated:, capacity: }].
        def teams(user, people, start)
          settings = Attributes.read
          by_user = people.index_by { |p| p[:user].id }
          ::Project.visible(user).active.order(:name).select { |p| %i[scrum_team kanban_team].include?(Attributes.kind_of(p, settings)) }.map do |project|
            members = ::Member.where(project:).includes(:principal).filter_map { |m| m.principal if m.principal.is_a?(::User) }.uniq.map do |member|
              weeks = by_user[member.id]&.dig(:weeks).to_a[start, 2].to_a
              { user: member, allocated: weeks.sum { |w| w[:allocated].to_f }, capacity: weeks.sum { |w| w[:capacity].to_f } }
            end
            { project:, members:, allocated: members.sum { |m| m[:allocated] }, capacity: members.sum { |m| m[:capacity] } }
          end
        end

        # A person's row: [{ week:, capacity:, allocated:, over: }] and their allocations by project.
        def row(user, allocations, availability, time_off, weeks)
          contract = (availability&.contract_hours || 40).to_f
          off = time_off.map { |t| [t.from_date, t.to_date] }
          { user:, contract:, availability:, time_off:, allocations:,
            weeks: Resources.load(weeks, contract:, time_off: off, allocations: allocations.map(&:to_rule)),
            projects: allocations.group_by(&:project).map { |project, list| { project:, hours: list.sum { |a| a.hours.to_f } } } }
        end

        # Whether a new allocation of a person fits.
        def fit(principal, project, hours:, from:, to:)
          weeks = Resources.weeks(from || Date.today)
          allocations = ::Planniq::Allocation.where(principal:).map(&:to_rule)
          availability = ::Planniq::Availability.find_by(user_id: principal.id)
          off = ::Planniq::TimeOff.where(user_id: principal.id).map { |t| [t.from_date, t.to_date] }
          Resources.fit({ project_id: project.id, hours:, from:, to: }, weeks:, contract: (availability&.contract_hours || 40).to_f,
                        time_off: off, allocations:, max_on_one: availability&.max_on_one || Resources::MAX_ON_ONE)
        end

        # Open work with an estimate that nobody is assigned to.
        def unstaffed(user, project_ids)
          ::WorkPackage.visible(user).where(project_id: project_ids, assigned_to_id: nil).where("estimated_hours > 0")
                       .joins(:status).where(statuses: { is_closed: false }).includes(:project, :type).order(:due_date).limit(UNSTAFFED).to_a
        end
      end
    end
  end
end
