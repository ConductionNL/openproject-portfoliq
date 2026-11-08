# frozen_string_literal: true

module OpenProject
  module Planniq
    # People (change people-and-account, ADRs 0022, 0023; OpPeople): who matches a search, who leads, which filter a
    # person is in, and their allocation over the next two weeks. Plain Ruby, tested without Rails; PeoplePage loads.
    module People
      FILTERS = %w[all team leads over external].freeze
      LEADING = /lead|manager|owner|master|train engineer|architect|executive/i

      class << self
        # Letters without accents, lower case: "Köhler" and "Kohler" are the same to a search.
        def fold(text) = text.to_s.unicode_normalize(:nfkd).gsub(/\p{Mn}/, "").downcase

        # Whether a person { name:, login:, mail:, home:, roles: [{ role:, project: }] } matches a search: every word
        # is found in the name, login, mail, home team, a role or a project.
        def matches?(person, query)
          words = fold(query).split
          return true if words.empty?

          hay = fold([person[:name], person[:login], person[:mail], person[:home], *Array(person[:roles]).flat_map { |r| [r[:role], r[:project]] }].compact.join(" "))
          words.all? { |w| hay.include?(w) }
        end

        def leads?(roles) = Array(roles).any? { |r| r[:role].to_s.match?(LEADING) }

        # Allocated share of capacity over weeks [{ capacity:, allocated: }], in percent; nil without capacity.
        def allocated(weeks)
          cap = weeks.sum { |w| w[:capacity].to_f }
          cap.positive? ? (100.0 * weeks.sum { |w| w[:allocated].to_f } / cap).round : nil
        end

        def in_filter?(person, filter)
          case filter
          when "team" then !person[:team].nil?
          when "leads" then leads?(person[:roles])
          when "over" then person[:allocated].to_i > 100
          when "external" then person[:home].to_s.start_with?("External")
          else true
          end
        end

        def counts(people) = FILTERS.to_h { |f| [f, people.count { |p| in_filter?(p, f) }] }

        # The colour group of a role chip, by the kind of workspace it is held in (OpPeople): a value stream, a train,
        # a team or, for everything else, a project.
        def role_group(kind)
          case kind&.to_sym
          when :portfolio then "stream"
          when :solution_train, :release_train then "train"
          when :scrum_team, :kanban_team then "team"
          else "project"
          end
        end

        # The calendar quarter a date falls in, as a range of dates, and its short name ("Q4").
        def quarter(date)
          first = Date.new(date.year, (((date.month - 1) / 3) * 3) + 1, 1)
          first..((first >> 3) - 1)
        end

        def quarter_name(date) = "Q#{((date.month - 1) / 3) + 1}"

        # The last full quarter before a date, as OpPeople counts cost: on 12 October that is Q3.
        def last_quarter(date) = quarter(quarter(date).first - 1)
        def last_quarter_name(date) = quarter_name(quarter(date).first - 1)

        # The roles worth showing: plain membership and project admin say nothing when a person has a real role.
        QUIET = ["Member", "Project admin"].freeze
        def telling(roles) = roles.reject { |r| QUIET.include?(r[:role]) }.presence || roles

        # What booked hours cost at a rate, in whole euros; nil without a rate or hours.
        def cost(rate, hours) = rate && hours.to_f.positive? ? (rate.to_f * hours.to_f).round : nil

        def id_label(id) = "U-#{id}"

        # A cost as OpPeople writes it: "€ 33.4k" from a thousand, else whole euros.
        def money(amount)
          return "–" if amount.nil?
          return "€ #{amount.round}" if amount.abs < 1000

          whole, tenth = ((amount / 100.0).round / 10.0).to_s.split(".")
          whole = whole.gsub(/(\d)(?=(\d{3})+\z)/, '\1,')
          "€ #{whole}#{".#{tenth}" unless tenth == '0'}k"
        end
      end
    end
  end
end
