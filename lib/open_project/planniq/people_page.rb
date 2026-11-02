# frozen_string_literal: true

module OpenProject
  module Planniq
    # People in the running OpenProject (change people-and-account): everyone in the projects a person can see, with
    # their home team (their first group), their Scrum team, every role they hold and their allocation over the next
    # two weeks; cost rates only for who may see rates. The rules are in People. Needs Rails.
    module PeoplePage
      class << self
        def rates?(user) = user.admin? || user.allowed_in_any_project?(:view_hourly_rates)

        # { people:, counts:, rates: } for a search and a filter.
        def load(user, query: "", filter: "all")
          project_ids = ::Project.visible(user).active.ids
          members = ::Member.where(project_id: project_ids).includes(:roles, :project, :principal).to_a
          users = members.map(&:principal).select { |p| p.is_a?(::User) && p.active? }.uniq.sort_by(&:name)
          groups = homes(users)
          teams = AgilePages.teams_of_people(users.map(&:id))
          load_rows = ResourcesPage.load(user)[:people].to_h { |r| [r[:user].id, People.allocated(r[:weeks].first(2))] }
          rates = rates?(user) ? hourly_rates(users) : {}
          people = users.map do |u|
            roles = members.select { |m| m.principal == u }.flat_map { |m| m.roles.map { |r| { role: r.name, project: m.project.name, project_obj: m.project } } }
            { user: u, name: u.name, login: u.login, mail: u.mail, home: groups[u.id], team: teams[u.id], roles:,
              allocated: load_rows[u.id], rate: rates[u.id] }
          end
          found = people.select { |p| People.matches?(p, query) }
          { people: found.select { |p| People.in_filter?(p, filter) }, counts: People.counts(found), rates: rates?(user) }
        end

        private

        # { user_id => the name of their first group }.
        def homes(users)
          ::Group.includes(:users).where(users: { id: users.map(&:id) }).order(:lastname).each_with_object({}) do |group, out|
            group.users.each { |u| out[u.id] ||= group.name }
          end
        rescue StandardError
          {}
        end

        def hourly_rates(users)
          fallback = MoneyPages.rate
          own = if defined?(::DefaultHourlyRate)
                  ::DefaultHourlyRate.where(user_id: users.map(&:id)).where(valid_from: ..Date.today).order(:valid_from).to_a.index_by(&:user_id)
                else
                  {}
                end
          users.to_h { |u| [u.id, own[u.id]&.rate&.to_f || fallback] }
        end
      end
    end
  end
end
