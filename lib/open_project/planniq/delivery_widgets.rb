# frozen_string_literal: true

module OpenProject
  module Planniq
    # The Delivery widgets (16 November 2026, design-system ADR 0039): on a project's Overview about that project and
    # the projects under it, on Home about every project that delivers, as global Delivery has them. They read what the
    # Delivery pages read (DeliveryPages): versions, Forgejo's pull requests, the deploys and the test plans, so a
    # page and its widgets agree. Each answers { items: ... } or { rows: ... }; a widget with nothing says so.
    module DeliveryWidgets
      KEYS = %w[delivery_overview delivery_teams delivery_releases delivery_prs delivery_pipelines delivery_tests].freeze
      LIST = 6

      module_function

      def handles?(key) = KEYS.include?(key.to_s)

      # project: the project of the Overview, or nil on Home.
      def load(key, user, project = nil, today: Date.today)
        # On a project its whole tree that the person can see; on Home what global Delivery lists for them.
        rows = -> { DeliveryPages.overview(user, parent: project, all: project.present?)[:rows] }
        case key.to_s
        when "delivery_overview", "delivery_teams" then { rows: rows.call.first(8), project: }
        when "delivery_releases" then { items: releases(rows.call.map { |r| r[:project] }, today) }
        when "delivery_prs" then { items: pulls(rows.call) }
        when "delivery_pipelines" then pipelines(rows.call.map { |r| r[:project] }, project)
        when "delivery_tests" then { items: tests(rows.call, project) }
        end
      end

      # The coming releases first, then the last ones that shipped: each with its date, how much of its work is done,
      # and the furthest environment it reached.
      def releases(projects, today)
        versions = ::Version.where(project: projects).includes(:project).to_a.select(&:effective_date)
        coming = versions.select { |v| v.effective_date >= today }.sort_by(&:effective_date)
        past = versions.select { |v| v.effective_date < today }.sort_by(&:effective_date).reverse
        list = (coming + past).first(LIST)
        counts = ::WorkPackage.where(version_id: list.map(&:id)).joins(:status).group(:version_id, "statuses.is_closed").count
        deploys = ::Planniq::Deploy.where(project: projects, version: list.map(&:name), state: "done").pluck(:project_id, :version, :environment)
        list.map do |v|
          done = counts[[v.id, true]].to_i
          total = done + counts[[v.id, false]].to_i
          reached = Delivery::ENVIRONMENTS.reverse.find { |env| deploys.include?([v.project_id, v.name, env]) }
          { version: v, project: v.project, date: v.effective_date, done:, total:, ready: total.zero? ? nil : (100.0 * done / total).round,
            state: reached ? :"in_#{reached}" : (v.effective_date < today ? :past : v.status.to_sym) }
        end
      end

      # Open pull requests of the repositories, newest first, each with the work item it is about.
      def pulls(rows)
        rows.select { |r| r[:repo] }.uniq { |r| r[:repo] }.flat_map do |r|
          DeliveryPages.code(r[:repo])[:pulls].map { |pr| { pull: pr, repo: r[:repo], project: r[:project] } }
        end.sort_by { |x| [Delivery.pull_state(x[:pull]) == :open ? 0 : 1, -(Time.zone.parse(x[:pull]["updated_at"].to_s) || Time.at(0)).to_i] }
          .first(LIST).map do |x|
          pr = x[:pull]
          x.merge(state: Delivery.pull_state(pr), number: pr["number"], title: pr["title"], url: pr["html_url"],
                  item: Delivery.work_item_id(pr["title"]) || Delivery.work_item_id(pr.dig("head", "ref")))
        end
      end

      # The release pipeline: the version in each environment, in order, and the deploys waiting for a go; on Home,
      # the projects' latest deploys.
      def pipelines(projects, project)
        deploys = ::Planniq::Deploy.where(project: project ? [project] : projects).includes(:project, :work_package).order(created_at: :desc).to_a
        { stages: Delivery.environments(deploys.map(&:to_rule)).to_a, waiting: deploys.select { |d| d.state == "waiting" }.first(LIST),
          recent: deploys.first(LIST), global: project.nil? }
      end

      # Test plans: on a project each plan with passed, failed and blocked and the share passed; without plans, and on
      # Home, the last run of every project that tests.
      def tests(rows, project)
        if project
          cases = ::Planniq::TestCase.where(project:).to_a
          plans = cases.any? ? DeliveryPages.test_plans(project, cases)[:plans] : []
          return plans.map { |p| { name: p[:plan].name, project:, row: p[:row] } } if plans.any?
        end
        rows.select { |r| r[:tests] }.first(LIST).map do |r|
          t = r[:tests]
          ran = %w[passed failed blocked].sum { |k| t[k].to_i }
          { name: r[:project].name, project: r[:project], row: t.merge("rate" => t["rate"] || 0, "cases" => ran + t["not_run"].to_i) }
        end
      end
    end
  end
end
