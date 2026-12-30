# frozen_string_literal: true

module OpenProject
  module Planniq
    # The sums of Packages (OpPackages): Forgejo's list of package versions as a card per package and a line per
    # version. Plain Ruby over Forgejo's hashes.
    module Packages
      class << self
        # [{ name:, type:, latest:, count: }], newest package first; a list entry is Forgejo's { "name", "type",
        # "version", "created_at" }.
        def cards(list)
          list.group_by { |pkg| pkg["name"] }.map do |name, versions|
            latest = versions.max_by { |pkg| pkg["created_at"].to_s }
            { name:, type: latest["type"], latest: latest["version"], count: versions.length, at: latest["created_at"].to_s }
          end.sort_by { |card| card[:at] }.reverse
        end

        # What to type to get a package, by its kind; nil for a generic package, which has no client.
        def pull(type, host:, owner:, name:, version:)
          case type
          when "container" then "docker pull #{host}/#{owner}/#{name}:#{version}"
          when "helm" then "helm install #{name} --repo #{host}/api/packages/#{owner}/helm --version #{version}"
          end
        end

        # The lines of the versions table, newest first, with the facts a pipeline reported: facts maps
        # [package, version] to its { id:, run:, commit:, release:, alerts: }, running maps a version to environments.
        def versions(list, facts, running)
          list.sort_by { |pkg| pkg["created_at"].to_s }.reverse.map do |pkg|
            fact = facts[[pkg["name"], pkg["version"]]] || {}
            fact.merge(package: pkg["name"], version: pkg["version"], at: pkg["created_at"].to_s, runs_on: Array(running[pkg["version"]]))
          end
        end

        # The version whose insides show: the newest that has any.
        def inside(rows) = rows.find { |row| row[:inside].to_h.any? }
      end
    end
  end
end
