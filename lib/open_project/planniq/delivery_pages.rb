# frozen_string_literal: true

require "net/http"
require "uri"
require "json"
require "securerandom"
require "base64"
require "digest"

module OpenProject
  module Planniq
    # Delivery in the running OpenProject (change delivery): reads Forgejo with the connection's token and caches it
    # for a minute; keeps deploys and tests itself. A production deploy that a pipeline reports becomes a Decision in
    # the project and the pipeline's approval step polls until it is decided. The rules are in Delivery. Needs Rails.
    module DeliveryPages
      CACHE = 60.seconds

      # Forgejo's REST API. Every call answers [data, error]; an unreachable Forgejo never raises into a page.
      class Forge
        def initialize(settings = Attributes.read)
          @url = settings["forgejo_url"].to_s.chomp("/")
          @token = settings["forgejo_token"].to_s
        end

        def linked? = @url.present? && @token.present?

        def get(path, cache: true)
          return [nil, :not_linked] unless linked?

          key = key(path)
          hit = cache && Rails.cache.read(key)
          return [hit, nil] if hit

          data, error = call(Net::HTTP::Get, path)
          Rails.cache.write(key, data, expires_in: CACHE) if data && cache
          [data, error]
        end

        def post(path, body) = call(Net::HTTP::Post, path, body)

        # Drops a cached answer, after a change that it would hide.
        def forget(path) = Rails.cache.delete(key(path))

        def put(path, body) = call(Net::HTTP::Put, path, body)

        def patch(path, body) = call(Net::HTTP::Patch, path, body)

        private

        def key(path) = "planniq/forgejo/#{Digest::SHA256.hexdigest(@url + path)}"

        def call(klass, path, body = nil)
          uri = URI("#{@url}/api/v1#{path}")
          request = klass.new(uri, "Authorization" => "token #{@token}", "Content-Type" => "application/json", "Accept" => "application/json")
          request.body = body.to_json if body
          response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 3, read_timeout: 8) { |h| h.request(request) }
          return [JSON.parse(response.body.presence || "null"), nil] if response.is_a?(Net::HTTPSuccess)

          [nil, :"http_#{response.code}"]
        rescue StandardError => e
          Rails.logger.warn("[openproject-planniq] Forgejo #{path}: #{e.class}: #{e.message}")
          [nil, :unreachable]
        end
      end

      class << self
        # Links planniq to a Forgejo, makes a pipeline token, and puts the demo repository there. Safe to run again.
        def connect!(url:, token:, web: nil)
          settings = Attributes.read
          settings["forgejo_url"] = url
          settings["forgejo_web"] = web || url
          settings["forgejo_token"] = token
          settings["delivery_token"] ||= SecureRandom.hex(24)
          Setting.plugin_openproject_planniq = settings
          seed_repository!
        end

        def settings = Attributes.read

        # The repository of a project ("owner/name"), set in the project's Delivery; nil when it has none.
        def repo(project) = (settings["forgejo_repos"] || {})[project.id.to_s].presence

        def link_repo!(project, name)
          s = settings
          s["forgejo_repos"] = (s["forgejo_repos"] || {}).merge(project.id.to_s => name.to_s.strip.presence).compact
          Setting.plugin_openproject_planniq = s
        end

        def web_url(path = "") = "#{settings['forgejo_web'].to_s.chomp('/')}/#{path}"

        # What a Delivery tab shows: { repo:, error:, ... } per tab.
        def tab(project, tab, user)
          name = repo(project)
          base = { repo: name, linked: Forge.new.linked?, web: name && web_url(name), clone: name && web_url("#{name}.git") }
          case tab
          when "code" then base.merge(code(name))
          when "pipelines" then base.merge(pipelines(project, name))
          when "packages" then base.merge(packages(project, name))
          when "tests" then base.merge(tests(project))
          else base.merge(releases(project, user))
          end
        end

        def code(name)
          return { error: nil, branches: [], pulls: [], commits: [] } unless name

          forge = Forge.new
          branches, error = forge.get("/repos/#{name}/branches")
          pulls, = forge.get("/repos/#{name}/pulls?state=all&limit=20")
          commits, = forge.get("/repos/#{name}/commits?limit=10&stat=false")
          { error:, branches: Array(branches), pulls: Array(pulls), commits: Array(commits) }
        end

        def pipelines(project, name)
          runs, error = name ? Forge.new.get("/repos/#{name}/actions/tasks?limit=20") : [nil, nil]
          deploys = ::Planniq::Deploy.where(project:).order(created_at: :desc).to_a
          { error:, runs: Array(runs.is_a?(Hash) ? runs["workflow_runs"] : runs), environments: Delivery.environments(deploys.map(&:to_rule)),
            waiting: deploys.select { |d| d.state == "waiting" }, deploys: deploys.first(20) }
        end

        def packages(project, name)
          owner = name&.split("/")&.first
          list, error = owner ? Forge.new.get("/packages/#{owner}?limit=50") : [nil, nil]
          facts = ::Planniq::PackageVersion.where(repo: name.to_s)
          known = facts.pluck(:package).uniq
          # Forgejo lists everything of the owner; a project shows what its own repository publishes.
          list = Array(list).select { |pkg| known.include?(pkg["name"]) }
          rows = Packages.versions(list, fact_map(facts), running(project, name))
          host = URI(settings["forgejo_web"].to_s).then { |uri| [uri.host, uri.port].compact.join(":") }
          cards = Packages.cards(list).map { |card| card.merge(pull: Packages.pull(card[:type], host:, owner:, name: card[:name], version: card[:latest])) }
          { error:, cards:, rows:, inside: Packages.inside(rows), registry: owner && web_url("#{owner}/-/packages") }
        end

        def tests(project)
          cases = ::Planniq::TestCase.where(project:).order(:suite, :id).to_a
          runs = ::Planniq::TestRun.where(project:).includes(results: :bug).order(created_at: :desc).limit(10).to_a
          { suites: cases.group_by(&:suite), cases:, runs:, **test_plans(project, cases),
            summaries: runs.to_h { |r| [r.id, Delivery.summary(r.results.map { |x| { state: x.state } }, cases.length)] } }
        end

        # The plans of a project with their suites, and the four figures above them.
        def test_plans(project, cases)
          last = ::Planniq::TestResult.joins(:run).where(test_case_id: cases.map(&:id)).includes(:run).order("planniq_test_runs.created_at").to_a.index_by(&:test_case_id)
          states = ->(list) { list.map { |c| last[c.id]&.state } }
          by_suite = cases.group_by(&:suite)
          plans = ::Planniq::TestPlan.where(project:).order(:id).map do |plan|
            own = plan.suites.flat_map { |s| by_suite[s] || [] }
            { plan:, row: Delivery.plan_row(states.call(own)), suites: plan.suites.map { |s| { name: s, row: Delivery.plan_row(states.call(by_suite[s] || [])) } } }
          end
          piped = cases.count { |c| last[c.id]&.run&.source == "pipeline" }
          bugs = last.values.count { |r| r.state == "failed" && r.bug && !r.bug.status&.is_closed }
          { plans:, lead: plans.first, automated: cases.empty? ? 0 : (100.0 * piped / cases.length).round, open_bugs: bugs }
        end

        def releases(project, _user)
          versions = ::Version.where(project:).order(effective_date: :desc).to_a
          deploys = ::Planniq::Deploy.where(project:).order(created_at: :desc).to_a
          { versions:, deploys: deploys.group_by(&:version) }
        end

        # A work item's Development: its branch, pull requests, runs, and the test results that opened it as a bug.
        def development(wp)
          name = repo(wp.project)
          code = code(name)
          runs = name ? pipelines(wp.project, name)[:runs] : []
          mine = Delivery.for_work_item(wp.id, branches: code[:branches], pulls: code[:pulls], runs:)
          { repo: name, error: code[:error], linked: Forge.new.linked?, web: name && web_url(name),
            branch: Delivery.branch_name(wp.id, wp.subject), **mine,
            bugs: ::Planniq::TestResult.where(bug: wp).includes(:test_case, :run).to_a }
        end

        # Start work: a branch named after the work item, from the repository's default branch.
        def start_work!(wp)
          name = repo(wp.project) || (return [nil, :no_repository])
          forge = Forge.new
          info, error = forge.get("/repos/#{name}", cache: false)
          return [nil, error] unless info

          branch = Delivery.branch_name(wp.id, wp.subject)
          existing, = forge.get("/repos/#{name}/branches/#{branch}", cache: false)
          return [branch, nil] if existing

          _, error = forge.post("/repos/#{name}/branches", { new_branch_name: branch, old_branch_name: info["default_branch"] })
          forge.forget("/repos/#{name}/branches")
          error ? [nil, error] : [branch, nil]
        end

        # A pipeline reports a deploy. Production waits for approval as a Decision in the project.
        # Starts the first workflow of a repository by hand: true, or the reason it could not.
        def run_pipeline!(name)
          forge = Forge.new
          list, error = forge.get("/repos/#{name}/contents/.forgejo/workflows", cache: false)
          file = Array(list).first&.dig("name")
          return error || :no_workflow unless file

          info, = forge.get("/repos/#{name}", cache: false)
          _, failed = forge.post("/repos/#{name}/actions/workflows/#{file}/dispatches", { ref: info&.dig("default_branch") || "main" })
          failed || true
        end

        # What a pipeline says about a version it published. The registry itself is Forgejo's.
        def report_package!(repo:, package:, version:, **facts)
          record = ::Planniq::PackageVersion.find_or_initialize_by(repo:, package:, version:)
          record.update!(facts.compact)
          record
        end

        def fact_map(facts)
          facts.to_h do |f|
            [[f.package, f.version], { id: f.id, run: f.run, commit: f.commit_ref, release: f.release, alerts: f.alerts, inside: f.inside }]
          end
        end

        # Where each version runs, over every project that shares the repository.
        def running(project, repository)
          ids = (settings["forgejo_repos"] || {}).select { |_, repo| repo == repository }.keys.map(&:to_i) | [project.id]
          ::Planniq::Deploy.where(project_id: ids, state: "done").group_by(&:version).transform_values { |ds| ds.map(&:environment).uniq }
        end

        # Every package version of the listed repositories, for global Delivery.
        def registry(rows)
          repos = rows.filter_map { |r| r[:repo] }.uniq
          facts = ::Planniq::PackageVersion.where(repo: repos).to_a
          by_name = facts.group_by(&:package).transform_values { |list| list.first.repo }
          repos.map { |repo| repo.split("/").first }.uniq.flat_map do |owner|
            list, = Forge.new.get("/packages/#{owner}?limit=50")
            Array(list).filter_map do |pkg|
              repo = by_name[pkg["name"]] or next
              { pkg:, project: rows.find { |r| r[:repo] == repo }&.dig(:project), fact: facts.find { |f| f.package == pkg["name"] && f.version == pkg["version"] } }
            end
          end.sort_by { |row| row[:pkg]["created_at"].to_s }.reverse
        end

        def report_deploy!(project, version:, environment:, run_url: nil)
          env = Delivery::ENVIRONMENTS.include?(environment) ? environment : "development"
          deploy = ::Planniq::Deploy.create!(project:, version:, environment: env, run_url:, state: env == "production" ? "waiting" : "done")
          if env == "production"
            type = ::Type.find_by(name: "Decision") || ::Type.find_by!(name: "Task")
            ::Project.reflect_on_association(:project_types).klass.find_or_create_by!(project_id: project.id, type_id: type.id)
            wp = ::WorkPackage.new(project:, type:, subject: "Deploy #{version} to production", author: ::User.system, priority: ::IssuePriority.default,
                                   status: ::Status.find_by(name: "Waiting") || ::Status.default,
                                   description: ["A pipeline waits for this approval.", run_url].compact.join(" "))
            wp.save!(validate: false)
            DecidePages.chain!(wp, [release_manager(project)])
            deploy.update!(work_package: wp)
          end
          deploy
        end

        # What the approval step of the pipeline hears; an approved deploy is then done.
        def answer!(deploy)
          return deploy.state == "rejected" ? "rejected" : "approved" unless deploy.state == "waiting"

          steps = ::Planniq::Approval.where(work_package_id: deploy.work_package_id).map(&:to_rule)
          answer = Delivery.deploy_answer(Decide.state(steps))
          deploy.update!(state: answer == "approved" ? "done" : "rejected") unless answer == "waiting"
          answer
        end

        # Results that a pipeline reports: cases by title, made when new; a failure opens a bug.
        def report_results!(project, name:, results:, user: nil, source: "pipeline")
          run = ::Planniq::TestRun.create!(project:, name:, source:, user:)
          Array(results).each do |r|
            test_case = ::Planniq::TestCase.find_or_create_by!(project:, suite: r["suite"].presence || "Pipeline", title: r["title"].to_s)
            record!(run, test_case, r["state"].to_s, r["note"].to_s)
          end
          run
        end

        def record!(run, test_case, state, note = "")
          return unless Delivery::RESULTS.include?(state)

          result = ::Planniq::TestResult.find_or_initialize_by(run:, test_case:)
          result.update!(state:, note: note.presence)
          result.update!(bug: open_bug(test_case, run, note)) if state == "failed" && result.bug.nil?
          result
        end

        def runs_of(name)
          data, = Forge.new.get("/repos/#{name}/actions/tasks?limit=20")
          Array(data.is_a?(Hash) ? data["workflow_runs"] : data)
        end

        # The runs of every repository for global Pipelines, newest first.
        def global_runs(rows)
          rows.filter_map { |r| r[:repo] && [r[:repo], r[:project]] }.uniq(&:first).flat_map do |name, project|
            runs_of(name).map { |run| run.merge("repo" => name, "project" => project) }
          end.sort_by { |run| run["created_at"].to_s }.reverse.first(30)
        end

        def open_pulls(name)
          list, = Forge.new.get("/repos/#{name}/pulls?state=open&limit=50")
          Array(list).length
        end

        # A train adds up its teams (OpDelivery): open pull requests and alerts, the worst pipeline and test rate.
        def add_up(rows)
          rows.each do |r|
            next unless r[:row][:kind] == :release_train && r[:repo].nil?

            under = rows.select { |x| x[:project].ancestors.include?(r[:project]) && (x[:repo] || x[:tests]) }
            next if under.empty?

            failing = under.sum { |x| x[:pipeline][:count].to_i }
            r[:pulls] = under.sum { |x| x[:pulls].to_i }
            r[:pipeline] = failing.positive? ? { state: :failing, count: failing } : { state: :healthy }
            r[:alerts] = under.sum { |x| x[:alerts].to_i }
            r[:tests] ||= under.filter_map { |x| x[:tests] }.min_by { |t| t["rate"].to_i }
            r[:cadence] ||= under.filter_map { |x| x[:cadence] }.first
            r[:environments] = under.find { |x| x[:environments].present? }&.dig(:environments) || r[:environments]
            r[:next_release] ||= under.filter_map { |x| x[:next_release] }.min_by(&:effective_date)
          end
        end

        # What a tab of global Delivery lists, from the rows of the overview.
        def global(tab, rows)
          projects = rows.map { |r| r[:project] }
          case tab
          when "releases" then ::Version.where(project: projects).includes(:project).order(Arel.sql("effective_date DESC NULLS LAST")).limit(60).to_a
          when "code" then rows.select { |r| r[:repo] }.uniq { |r| r[:repo] }.map { |r| code_row(r) }
          when "pipelines" then ::Planniq::Deploy.where(project: projects).includes(:project).order(created_at: :desc).limit(40).to_a
          when "packages" then registry(rows)
          when "tests" then ::Planniq::TestRun.where(project: projects).includes(:project, :results).order(created_at: :desc).limit(40).to_a
          else []
          end
        end

        def global_counts(rows)
          projects = rows.map { |r| r[:project] }
          { "releases" => ::Version.where(project: projects).count, "code" => rows.filter_map { |r| r[:repo] }.uniq.length,
            "pipelines" => ::Planniq::Deploy.where(project: projects).count,
            "packages" => ::Planniq::Deploy.where(project: projects, state: "done").distinct.count(:version),
            "tests" => ::Planniq::TestRun.where(project: projects).count }
        end

        def code_row(row)
          data = code(row[:repo])
          { project: row[:project], repo: row[:repo], pulls: data[:pulls].count { |x| x["state"] == "open" }, branches: data[:branches].length,
            commit: data[:commits].first, web: web_url(row[:repo]) }
        end

        # A pipeline of the demo: a commit to main starts it on the runner, which has the label host.
        def seed_pipeline(forge, name, failing)
          path = ".forgejo/workflows/checks.yml"
          have, = forge.get("/repos/#{name}/contents/#{path}", cache: false)
          return allow_manual_runs(forge, name, path, have) if have

          forge.patch("/repos/#{name}", { has_actions: true })
          steps = ["      - run: echo Checks passed"]
          steps << "      - run: exit 1" if failing
          body = (["on: [push, workflow_dispatch]", "jobs:", "  checks:", "    runs-on: host", "    steps:"] + steps).join("\n")
          forge.post("/repos/#{name}/contents/#{path}", { content: Base64.strict_encode64("#{body}\n"), message: "Add the checks", branch: "main" })
        end

        # A pipeline made before Run pipeline existed starts on a push only.
        def allow_manual_runs(forge, name, path, have)
          text = Base64.decode64(have["content"].to_s)
          return unless text.include?("on: [push]")

          forge.put("/repos/#{name}/contents/#{path}", { content: Base64.strict_encode64(text.sub("on: [push]", "on: [push, workflow_dispatch]")),
                                                         sha: have["sha"], message: "Allow manual runs", branch: "main" })
        end

        # A demo repository with its open pull requests. Safe to run again.
        def seed_repo(repository, description, pulls, failing: false)
          forge = Forge.new
          owner = forge_user(forge) || (return nil)
          name = "#{owner}/#{repository}"
          info, = forge.get("/repos/#{name}", cache: false)
          unless info
            forge.post("/user/repos", { name: repository, auto_init: true, default_branch: "main", description: })
            10.times { forge.get("/repos/#{name}/branches/main", cache: false).first ? break : sleep(0.5) }
          end
          have, = forge.get("/repos/#{name}/pulls?state=open&limit=50", cache: false)
          (Array(have).length...pulls).each do |i|
            branch = "op-demo-#{i + 1}"
            forge.post("/repos/#{name}/contents/notes-#{i + 1}.md", { content: Base64.strict_encode64("# Notes #{i + 1}\n"), message: "Notes #{i + 1}", new_branch: branch, branch: "main" })
            forge.post("/repos/#{name}/pulls", { title: "Change #{i + 1} for #{description}", head: branch, base: "main" })
          end
          forge.forget("/repos/#{name}/pulls?state=open&limit=50")
          seed_pipeline(forge, name, failing)
          name
        end

        # Global Delivery: per project with a repository its production version, waiting deploys and last test run;
        # filtered to one train or program and what is under it.
        # What delivers, as OpDelivery lists it: release trains, teams and projects, in the order of Projects. Portfolios,
        # solution trains and programs have no Delivery of their own.
        DELIVERS = %i[release_train scrum_team project subproject].freeze

        # all: every project the person can see, not only an administrator's own (a project's Delivery widgets).
        def overview(user, parent: nil, all: false)
          order = ProjectRows.build(ProjectRows.load(user:, archived: false, all:))[:rows]
          levels = order.to_h { |row| [row[:id], row] }
          projects = ::Project.visible(user).active.where(id: levels.keys).to_a.select { |p| DELIVERS.include?(Attributes.kind_of(p)) }
          projects = projects.select { |p| p == parent || p.ancestors.include?(parent) } if parent
          deploys = ::Planniq::Deploy.where(project: projects).to_a.group_by(&:project_id)
          runs = ::Planniq::TestRun.where(project: projects).includes(:results).order(created_at: :desc).to_a.group_by(&:project_id)
          places = order.each_with_index.to_h { |row, i| [row[:id], i] }
          rows = projects.sort_by { |p| places[p.id] }.map do |p|
            last = runs[p.id]&.first
            cases = ::Planniq::TestCase.where(project: p).count
            name = repo(p)
            summary = last && Delivery.summary(last.results.map { |x| { state: x.state } }, cases)
            days = (deploys[p.id] || []).select { |d| d.environment == "production" && d.state == "done" }.map { |d| d.created_at.to_date }
            { project: p, repo: name, row: levels[p.id], pulls: name ? open_pulls(name) : nil,
              pipeline: (name && Delivery.pipeline_from_runs(runs_of(name))) || Delivery.pipeline(summary),
              alerts: summary ? summary["failed"].to_i : 0, cadence: Delivery.cadence(days),
              next_release: p.versions.select { |v| v.effective_date && v.effective_date >= Date.today }.min_by(&:effective_date),
              deploys: (deploys[p.id] || []).length, environments: Delivery.environments((deploys[p.id] || []).map(&:to_rule)),
              waiting: (deploys[p.id] || []).count { |d| d.state == "waiting" },
              tests: last && Delivery.summary(last.results.map { |x| { state: x.state } }, cases) }
          end
          add_up(rows)
          # What ships comes first, as OpDelivery lists it; the rest keeps the order of Projects under it.
          rows = rows.each_with_index.sort_by { |r, i| [r[:repo] || r[:pulls] ? 0 : 1, i] }.map(&:first)
          { rows:, waiting: ::Planniq::Deploy.where(project: projects, state: "waiting").includes(:project, :work_package).to_a,
            insights: { waiting: rows.sum { |r| r[:waiting] }, failing: rows.count { |r| r[:tests] && r[:tests]["failed"].positive? },
                        deploys: ::Planniq::Deploy.where(project: projects, state: "done").where(updated_at: 7.days.ago..).count } }
        end

        private

        # Who approves deploys to production: the release manager in the settings (a login), else the administrator.
        def release_manager(_project)
          ::User.find_by(login: settings["release_manager"].presence || "admin") || ::User.admin.first
        end

        def open_bug(test_case, run, note)
          project = test_case.project
          type = ::Type.find_by(name: "Bug") || ::Type.find_by!(name: "Task")
          ::Project.reflect_on_association(:project_types).klass.find_or_create_by!(project_id: project.id, type_id: type.id)
          bug = ::WorkPackage.new(project:, type:, subject: "Test failed: #{test_case.title}", author: run.user || ::User.system, priority: ::IssuePriority.default,
                                  status: ::Status.find_by(name: "New") || ::Status.default,
                                  description: ["#{test_case.suite} failed in #{run.name}.", note.presence].compact.join("\n\n"))
          bug.save!(validate: false)
          bug
        end

        # The demo repository of Northwind rollout Lyon: a README, a branch for a work item and a pull request.
        def seed_repository!
          project = ::Project.find_by(identifier: "northwind-rollout-lyon") || return
          forge = Forge.new
          name = "#{forge_user(forge)}/northwind-rollout-lyon"
          info, = forge.get("/repos/#{name}", cache: false)
          unless info
            forge.post("/user/repos", { name: "northwind-rollout-lyon", auto_init: true, default_branch: "main", description: "Northwind rollout Lyon" })
            # A new repository gets its first commit a moment later.
            10.times { forge.get("/repos/#{name}/branches/main", cache: false).first ? break : sleep(0.5) }
          end
          link_repo!(project, name)
          wp = ::WorkPackage.find_by(project:, subject: "Folder link breaks on rename") || return
          branch, = start_work!(wp)
          return unless branch

          pulls, = forge.get("/repos/#{name}/pulls?state=all", cache: false)
          return if Array(pulls).any?

          readme, = forge.get("/repos/#{name}/contents/README.md?ref=#{branch}", cache: false)
          forge.put("/repos/#{name}/contents/README.md", { branch:, sha: readme && readme["sha"], message: "Keep folder links on rename (##{wp.id})",
                                                                content: Base64.strict_encode64("# Northwind rollout Lyon\n\nFolder links survive a rename.\n") })
          forge.post("/repos/#{name}/pulls", { title: "Keep folder links on rename (##{wp.id})", head: branch, base: "main" })
        end

        def forge_user(forge)
          me, = forge.get("/user", cache: false)
          me && me["login"]
        end
      end
    end
  end
end
