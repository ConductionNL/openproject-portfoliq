# frozen_string_literal: true

module OpenProject
  module Planniq
    # People (change people-and-account, ADRs 0022, 0023; OpPeople): who matches a search, who leads, which filter a
    # person is in, and their allocation over the next two weeks. Plain Ruby, tested without Rails; PeoplePage loads.
    module People
      FILTERS = %w[all team leads over].freeze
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
          else true
          end
        end

        def counts(people) = FILTERS.to_h { |f| [f, people.count { |p| in_filter?(p, f) }] }
      end
    end
  end
end
