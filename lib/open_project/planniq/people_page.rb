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
          hours = rates.empty? ? {} : ::TimeEntry.where(user_id: users.map(&:id), spent_on: People.quarter(Date.today)).group(:user_id).sum(:hours)
          settings = Attributes.read
          groups_of = Hash.new { |h, project| h[project] = People.role_group(Attributes.kind_of(project, settings)) }
          titles = job_titles(users)
          people = users.map do |u|
            roles = members.select { |m| m.principal == u }.flat_map do |m|
              m.roles.map { |r| { role: r.name, project: m.project.name, project_obj: m.project, group: groups_of[m.project] } }
            end
            { user: u, id: People.id_label(u.id), name: u.name, login: u.login, mail: u.mail, title: titles[u.id], home: groups[u.id],
              team: teams[u.id], roles:, allocated: load_rows[u.id], rate: rates[u.id], cost: People.cost(rates[u.id], hours[u.id]) }
          end
          found = people.select { |p| People.matches?(p, query) }
          shown = found.select { |p| People.in_filter?(p, filter) }
          { people: shown, counts: People.counts(found), rates: rates?(user), quarter: People.quarter_name(Date.today),
            homes: shown.filter_map { |p| p[:home] }.uniq.size, roles: shown.sum { |p| p[:roles].size },
            cost: shown.sum { |p| p[:cost].to_i } }
        end

        private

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
