# frozen_string_literal: true

module OpenProject
  module Planniq
    # People in the running OpenProject (change people-and-account): everyone in the projects a person can see, with
    # their home team (their first group), their Scrum team, every role they hold and their allocation over the next
    # two weeks; cost rates only for who may see rates. The rules are in People. Needs Rails.
    module PeoplePage
      class << self
        def rates?(user) = user.admin? || user.allowed_in_any_project?(:view_hourly_rates)

        # { people:, counts:, rates:, person: } for a search and a filter: the people of the projects someone is in, as
        # OpPeople says; an administrator may ask for everyone they can see (all: true). person: the one the panel shows.
        def load(user, query: "", filter: "all", all: false, person: nil)
          scope = ::Project.visible(user).active
          scope = scope.where(id: ::Member.where(user_id: user.id).select(:project_id)) unless all
          project_ids = scope.ids
          members = ::Member.where(project_id: project_ids).includes(:roles, :project, :principal).to_a
          users = members.map(&:principal).select { |p| p.is_a?(::User) && p.active? }.uniq.sort_by(&:name)
          groups = homes(users)
          teams = AgilePages.teams_of_people(users.map(&:id))
          load_rows = ResourcesPage.load(user)[:people].to_h { |r| [r[:user].id, People.allocated(r[:weeks].first(2))] }
          rates = rates?(user) ? hourly_rates(users) : {}
          hours = rates.empty? ? {} : ::TimeEntry.where(user_id: users.map(&:id), spent_on: People.last_quarter(Date.today)).group(:user_id).sum(:hours)
          staff = staff_numbers(users)
          settings = Attributes.read
          groups_of = Hash.new { |h, project| h[project] = People.role_group(Attributes.kind_of(project, settings)) }
          titles = job_titles(users)
          people = users.map do |u|
            roles = members.select { |m| m.principal == u }.flat_map do |m|
              m.roles.map { |r| { role: r.name, project: m.project.name, project_obj: m.project, group: groups_of[m.project], since: m.created_at&.to_date } }
            end
            roles = People.telling(roles)
            { user: u, id: staff[u.id] || People.id_label(u.id), staff: staff[u.id], hours: hours[u.id].to_f, name: u.name, login: u.login, mail: u.mail, title: titles[u.id], home: groups[u.id],
              team: teams[u.id], roles:, allocated: load_rows[u.id], rate: rates[u.id], cost: People.cost(rates[u.id], hours[u.id]) }
          end
          people = people.sort_by { |p| [p[:staff] ? 0 : 1, p[:staff].to_s, p[:name]] }
          found = people.select { |p| People.matches?(p, query) }
          shown = found.select { |p| People.in_filter?(p, filter) }
          chosen = shown.find { |p| p[:user].id == person.to_i } || shown.find { |p| p[:user].id == user.id } || shown.first
          { people: shown, counts: People.counts(found), rates: rates?(user), quarter: People.last_quarter_name(Date.today),
            person: chosen && panel(chosen),
            homes: shown.filter_map { |p| p[:home] }.uniq.size, roles: shown.sum { |p| p[:roles].size },
            cost: shown.sum { |p| p[:cost].to_i } }
        end

        # The person panel under the list (OpPeople): their profile, every role with since when, and the money side.
        def panel(person)
          user = person[:user]
          profile = { "Line manager" => text("Line manager", user), "Location" => text("Location", user),
                      "Working time" => text("Working time", user), "Skills" => text("Skills", user) }
          charged = ::TimeEntry.where(user_id: user.id, spent_on: People.last_quarter(Date.today)).group(:project_id).sum(:hours)
                               .sort_by { |_, h| -h }.first(3).filter_map { |id, _| ::Project.find_by(id:)&.name }
          person.merge(profile:, charged:)
        end

        private

        def text(name, user)
          field = ::UserCustomField.find_by(name:) || return
          ::CustomValue.find_by(customized_type: "Principal", customized_id: user.id, custom_field_id: field.id)&.value.presence
        end

        # { user_id => staff number } from the user field "Staff number", when the organisation keeps one.
        def staff_numbers(users)
          field = ::UserCustomField.find_by(name: "Staff number") || (return {})
          ::CustomValue.where(customized_type: "Principal", customized_id: users.map(&:id), custom_field_id: field.id)
                       .where.not(value: [nil, ""]).pluck(:customized_id, :value).to_h
        end

        # { user_id => job title } from a user attribute named "Job title", when the organisation keeps one.
        def job_titles(users)
          field = ::UserCustomField.find_by(semantic_key: "job_title") || ::UserCustomField.find_by(name: "Job title")
          return {} unless field

          ::CustomValue.where(customized_type: "Principal", customized_id: users.map(&:id), custom_field_id: field.id)
                       .where.not(value: [nil, ""]).pluck(:customized_id, :value).to_h
        rescue StandardError
          {}
        end

        # { user_id => the name of their first group }.
        public def homes(users)
          ::GroupUser.where(user_id: users.map(&:id)).includes(:group).to_a.sort_by { |row| row.group.name.to_s }.each_with_object({}) do |row, out|
            out[row.user_id] ||= row.group.name
          end
        rescue StandardError
          {}
        end

        def hourly_rates(users)
          own = if defined?(::DefaultHourlyRate)
                  ::DefaultHourlyRate.where(user_id: users.map(&:id)).where(valid_from: ..Date.today).order(:valid_from).to_a.index_by(&:user_id)
                else
                  {}
                end
          # Someone without a rate of their own, such as a customer, shows none (OpPeople's "–").
          users.to_h { |u| [u.id, own[u.id]&.rate&.to_f] }
        end
      end
    end
  end
end
