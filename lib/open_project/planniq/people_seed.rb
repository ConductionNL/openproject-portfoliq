# frozen_string_literal: true

module OpenProject
  module Planniq
    # The sixteen people of OpPeople in the demo: their staff number, job title, home team, roles in projects and
    # teams, hourly rate, allocation over the next two weeks and hours in the last quarter, so People shows the board's
    # figures. A board role the instance has no role for takes the nearest standard role; a role on a value stream, a
    # goal or a project the demo does not have is left out. Runs again without harm: it only adds what is missing and
    # tops figures up to the board's. Needs Rails.
    module PeopleSeed
      # name => [staff number, job title, home team, rate, allocated %, cost last quarter, [[role, project identifier]]]
      PEOPLE = {
        "Olivia Brandt" => ["U-101", "Delivery lead", "Delivery and projects", 95, 75, 33_400,
                            [["Project manager", "northwind-rollout-lyon"], ["Product owner", "team-lyon"]]],
        "Tom Achterberg" => ["U-102", "Senior developer", "Platform", 90, 100, 42_300,
                             [["Scrum master", "team-lyon"], ["Developer", "team-lyon"]]],
        "Priya Raman" => ["U-103", "Developer", "Platform", 85, 100, 36_600,
                          [["Developer", "team-lyon"], ["Developer", "team-core"], ["Developer", "netzausbau-nord"]]],
        "Lars Jensen" => ["U-104", "System architect", "Platform", 98, 75, 39_200,
                          [["System or solution architect", "workplace-art"], ["System or solution architect", "workplace-solution-train"],
                           ["Release train engineer", "identity-art"], ["Developer", "team-core"]]],
        "Jana Köhler" => ["U-105", "GIS engineer", "Field and data", 80, 125, 37_300,
                           [["Project manager", "netzausbau-nord"], ["Release train engineer", "grid-art"], ["Data specialist", "team-core"]]],
        "Henrik Vogel" => ["U-106", "UX designer", "Web and UX", 75, 63, 21_600,
                           [["UX designer", "team-lyon"], ["Release train engineer", "citizen-art"]]],
        "Bernd Krüger" => ["U-107", "Program manager", "Delivery and projects", 92, 100, 43_200,
                            [["Program manager", "data-centre-move-kiel"], ["Project manager", "server-migration-kiel"]]],
        "Petra Lange" => ["U-108", "Project manager", "Delivery and projects", 88, 56, 33_400,
                          [["Project manager", "records-archive-migration"], ["Project manager", "scanning-and-indexing"],
                           ["Project manager", "archive-system-tender"]]],
        "Anke Petersen" => ["U-109", "Head of digital workplace", "Management", 110, nil, 13_200,
                            [["Steering committee or board member", "server-migration-kiel"]]],
        "Jens Hansen" => ["U-110", "Head of citizen services", "Management", 105, nil, 10_100,
                          [["Steering committee or board member", "server-migration-kiel"]]],
        "Maren Clausen" => ["U-111", "Head of infrastructure", "Management", 100, 50, 21_000,
                            [["Solution train engineer", "workplace-solution-train"], ["Project assurance", "server-migration-kiel"]]],
        "Sven Möller" => ["U-112", "Data centre operator", "External, Kieler Rechenzentrum", 120, 80, 36_000,
                           [["Steering committee or board member", "server-migration-kiel"], ["Project manager", "network-migration"]]],
        "Marc Dubois" => ["U-113", "Project owner, Ville de Lyon", "External, customer", nil, nil, nil,
                          [["Project owner", "northwind-rollout-lyon"]]],
        "Hauke Jessen" => ["U-114", "Product manager", "Delivery and projects", 95, 90, 38_000,
                           [["Product owner", "team-core"], ["Product or solution manager", "workplace-art"],
                            ["Product or solution manager", "workplace-solution-train"]]],
        "Jonas Weber" => ["U-115", "Release train engineer", "Delivery and projects", 92, 80, 27_600,
                          [["Release train engineer", "workplace-art"]]],
        "Nina Vogt" => ["U-116", "Agile coach", "Platform", 80, 50, 12_000, [["Scrum master", "team-core"]]]
      }.freeze
      # Olivia's profile as the person panel on OpPeople shows it.
      OLIVIA = { "Line manager" => "Anke Petersen", "Location" => "Kiel", "Working time" => "36 h, Monday to Friday",
                 "Skills" => "PM², SAFe, customer rollouts" }.freeze
      SINCE = { ["Olivia Brandt", "northwind-rollout-lyon"] => Date.new(2026, 3, 2), ["Olivia Brandt", "team-lyon"] => Date.new(2026, 1, 5) }.freeze

      class << self
        def seed!(report = [], today: Date.today)
          staff = field("Staff number")
          field("Line manager")
          PEOPLE.each do |name, (number, title, home, rate, percent, cost, roles)|
            user = find_user(name) || next
            set_value(staff, user, number)
            set_value(field("Job title"), user, title) if value(field("Job title"), user).blank?
            join_home(user, home)
            roles.each { |role, identifier| give_role(user, role, identifier) }
            set_rate(user, rate, today) if rate
            plan(user, percent, roles, today)
            log_quarter(user, cost / rate.to_f, roles, today) if cost && rate
          end
          tidy_roles
          olivia = find_user("Olivia Brandt")
          if olivia
            OLIVIA.each { |name, text| set_value(field(name), olivia, text) if value(field(name), olivia).blank? }
            SINCE.each do |(name, identifier), date|
              member = ::Member.find_by(user_id: find_user(name)&.id, project: ::Project.find_by(identifier:), entity_id: nil)
              member&.update_columns(created_at: date.to_time)
            end
          end
          report << "People: the sixteen people of OpPeople have their figures"
          report
        end

        # The user with the board's name.
        def find_user(name)
          first, last = name.split(" ", 2)
          ::User.find_by(firstname: first, lastname: last)
        end

        private

        # OpPeople's Tom holds Scrum master and Developer on Team Lyon, not the combined role as well; and Claire Martin
        # is not one of Northwind rollout Lyon's members there.
        def tidy_roles
          tom = find_user("Tom Achterberg")
          member = tom && ::Member.find_by(principal: tom, project: ::Project.find_by(identifier: "team-lyon"), entity_id: nil)
          combined = ::ProjectRole.find_by(name: "Scrum master and developer")
          if member && combined && member.roles.map(&:name).include?("Scrum master") && member.roles.include?(combined)
            member.member_roles.where(role_id: combined.id).destroy_all
          end
          claire = find_user("Claire Martin")
          ::Member.where(principal: claire, project: ::Project.find_by(identifier: "northwind-rollout-lyon")).destroy_all if claire
        end

        def field(name)
          ::UserCustomField.find_by(name:) ||
            ::UserCustomField.create!(name:, field_format: "string", is_required: false, editable: true, admin_only: name == "Staff number",
                                     custom_field_section_id: ::UserCustomFieldSection.order(:position).first&.id)
        end

        def value(field, user) = ::CustomValue.find_by(customized_type: "Principal", customized_id: user.id, custom_field_id: field.id)&.value

        def set_value(field, user, text)
          row = ::CustomValue.find_or_initialize_by(customized_type: "Principal", customized_id: user.id, custom_field_id: field.id)
          row.update!(value: text) unless row.value == text
        end

        def join_home(user, name)
          group = ::Group.find_by(lastname: name) || return
          group.add_members!([user]) unless group.users.include?(user)
        rescue StandardError
          nil
        end

        def give_role(user, role_name, identifier)
          project = ::Project.find_by(identifier:) || return
          role = ::ProjectRole.find_by(name: role_name) || return
          member = ::Member.find_by(principal: user, project:, entity_id: nil)
          if member
            member.roles << role unless member.roles.include?(role)
          else
            ::Member.create!(principal: user, project:, roles: [role])
          end
        end

        def set_rate(user, rate, today)
          return unless defined?(::DefaultHourlyRate)

          current = ::DefaultHourlyRate.where(user_id: user.id).where(valid_from: ..today).order(:valid_from).last
          ::DefaultHourlyRate.create!(user:, rate:, valid_from: today.beginning_of_year - 365) unless current&.rate.to_f == rate.to_f
        end

        # The allocation of the next two weeks brought to the board's percentage: what is there is scaled, and someone
        # with nothing planned gets one allocation on their first project; "not planned" stays without allocations.
        def plan(user, percent, roles, today)
          return if percent.nil?

          row = ResourcesPage.load(::User.find_by(admin: true) || user)[:people].find { |r| r[:user].id == user.id }
          now = row && People.allocated(row[:weeks].first(2))
          return if now == percent

          mine = ::Planniq::Allocation.where(principal_id: user.id).where("to_date IS NULL OR to_date >= ?", today).to_a
          if now.to_i.positive? && mine.any?
            factor = percent.to_f / now
            mine.each { |a| a.update!(hours: (a.hours.to_f * factor).round(1)) }
          else
            project = ::Project.find_by(identifier: roles.first&.last) || return
            contract = ::Planniq::Availability.find_by(user_id: user.id)&.contract_hours || 40
            ::Planniq::Allocation.create!(principal_id: user.id, project:, hours: (contract.to_f * percent / 100).round(1),
                                          from_date: today.beginning_of_week, to_date: today + 120)
          end
        end

        # The hours of the last full quarter brought to the board's cost: more than that is scaled down, less is topped
        # up on the first project of the person's roles.
        def log_quarter(user, hours, roles, today)
          quarter = People.last_quarter(today)
          entries = ::TimeEntry.where(user:, spent_on: quarter).to_a
          logged = entries.sum { |e| e.hours.to_f }
          if logged > hours + 1
            factor = hours / logged
            entries.each { |e| e.update_columns(hours: (e.hours.to_f * factor).round(2), costs: e.costs && (e.costs.to_f * factor).round(2)) }
            return
          end
          missing = (hours - logged).round(1)
          return if missing < 1

          project = ::Project.find_by(identifier: roles.first&.last) || return
          item = ::WorkPackage.where(project:).order(:id).first || return
          weeks = (quarter.first.beginning_of_week..quarter.last).step(7).to_a
          weeks.each do |monday|
            entry = ::TimeEntry.new(user:, logged_by: user, project:, entity: item, activity: ::TimeEntryActivity.default || ::TimeEntryActivity.first,
                                    hours: (missing / weeks.length).round(2), spent_on: [monday + 2, quarter.first].max, comments: "Planned work")
            entry.save!(validate: false)
          end
        end
      end
    end
  end
end
