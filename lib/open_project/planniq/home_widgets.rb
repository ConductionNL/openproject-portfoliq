# frozen_string_literal: true

module OpenProject
  module Planniq
    # The home widgets that come from the other pages (OpHome's widget picker): each takes its data from the page it
    # comes from, for the project, train, team or portfolio of the person where it needs one (their own first, else
    # the first they can see). Every loader returns a hash for its partial; :context names the project it is about.
    # Needs Rails.
    module HomeWidgets
      LIST = 6
      EPIC = %w[Epic Capability].freeze
      FEATURES = %w[Feature Enabler].freeze
      HIERARCHY = ["Goal", "Key result", "Epic", "Capability", "Feature"].freeze

      KEYS = %w[work_table hierarchy dependencies strategic_goals portfolio_backlog portfolio_kanban lean_budget guardrails
                flow_metrics epics pi_objectives pi_features train_teams pi_roadmap pi_planner phases
                stages earned_value tolerances work_packages project_board risks project_requests members board roadmap
                timelines team_capacity calendar log_time budget_per_project wiki_page].freeze

      class << self
        def handles?(key) = KEYS.include?(key.to_s)

        # Runs the block with every widget about one project and what is under it (a project's Overview), not about
        # the person's own projects.
        def within(project)
          before = Thread.current[:planniq_widget_project]
          Thread.current[:planniq_widget_project] = project
          yield
        ensure
          Thread.current[:planniq_widget_project] = before
        end

        def fixed = Thread.current[:planniq_widget_project]

        # The projects a widget is about: the fixed project and what is under it, else the person's own.
        def ids_of(user) = fixed ? scope_of(fixed) : HomePage.send(:my_project_ids, user)

        def load(key, user, today: Date.today)
          send(:"load_#{key}", user, today, nil)
        end

        # The person's own project of one of the kinds, else the first visible one.
        def context(user, kinds, &filter)
          return fixed if fixed

          kinds = Array(kinds).map(&:to_sym)
          own = ::Project.active.where(id: ids_of(user)).order(:name).to_a
          seen = ::Project.visible(user).active.order(:name).to_a
          [own, seen].each do |list|
            found = list.find { |p| kinds.include?(Attributes.kind_of(p)&.to_sym) && (!filter || filter.call(p)) }
            return found if found
          end
          nil
        end

        def portfolio(user) = context(user, :portfolio)
        def train(user) = context(user, %i[release_train solution_train])

        # The one with what the widget shows first: the person's own, else any visible one; else as above.
        def portfolio_with_lean(user, year)
          context(user, :portfolio) { |p| ::Planniq::LeanBudget.exists?(project: p, year:) } || portfolio(user)
        end

        def train_with(user, &)
          context(user, %i[release_train solution_train], &) || train(user)
        end

        def objectives?(t)
          ::WorkPackage.where(project_id: scope_of(t)).joins(:type).where(types: { name: PiPages::OBJECTIVE }).exists?
        end

        def dependencies?(t)
          ids = ::WorkPackage.where(project_id: scope_of(t)).select(:id)
          ::Relation.where(relation_type: "follows", from_id: ids, to_id: ids).exists?
        end
        def scope_of(project) = [project.id] + project.descendants.where(active: true).pluck(:id)

        # A staged project, the one with tolerances first: it shows the whole PRINCE2 control.
        def staged(user)
          kinds = %i[project subproject program]
          staged = ->(p) { WaysOfWorking.staged?(Attributes.value_key(p, :way)) && ::Planniq::Stage.of(p).exists? }
          context(user, kinds) { |p| staged.call(p) && ::Planniq::RegisterItem.where(project: p, kind: "tolerance").exists? } ||
            context(user, kinds, &staged)
        end

        def phased(user)
          context(user, %i[project subproject program]) { |p| ::Project::Phase.where(project: p, active: true).exists? }
        end

        def my_project(user)
          context(user, %i[project subproject program]) { |p| Attributes.lead_id(p).to_i == user.id } ||
            context(user, %i[project subproject program])
        end

        private

        def open_work(user) = HomePage.send(:open_work, user)

        # Work items

        def load_work_table(user, _today, _team)
          # On a project's Overview the table is the one of its Work items page (10 November 2026, ADR 0039): the same
          # rows, columns, sorting and tree, for the project and the projects under it.
          return work_items_list(user, fixed) if fixed

          scope = open_work(user).where(project_id: ids_of(user))
          { items: scope.includes(:project, :status, :type, :assigned_to, :priority).order(::WorkPackage.arel_table[:due_date].asc.nulls_last).limit(8).to_a,
            total: scope.count }
        end

        def work_items_list(user, project)
          loaded = WorkItemRows.load(user:, state: "open", within: project)
          built = WorkItemRows.build(loaded[:entries], loaded[:projects], gather_loose: false)
          { list: true, project:, rows: built[:rows], groups: built[:groups], total: loaded[:total],
            assignees: ::User.where(id: built[:rows].filter_map { |row| row[:assignee_id] }.uniq).index_by(&:id) }
        end

        def load_hierarchy(user, _today, _team)
          scope = ::WorkPackage.visible(user).where(project_id: ids_of(user)).joins(:type).where(types: { name: HIERARCHY })
          roots = scope.where(parent_id: nil).includes(:type, :status, :project).order(:id).to_a
          children = scope.where(parent_id: roots.map(&:id)).includes(:type, :status).order(:id).to_a.group_by(&:parent_id)
          roots = roots.sort_by { |wp| [children[wp.id] ? 0 : 1, HIERARCHY.index(wp.type&.name).to_i, wp.id] }.first(4)
          { rows: roots.flat_map { |wp| [{ wp:, depth: 0, count: children[wp.id].to_a.length }] + children[wp.id].to_a.first(3).map { |c| { wp: c, depth: 1, count: 0 } } } }
        end

        def load_dependencies(user, _today, _team)
          mine = open_work(user).where(project_id: ids_of(user)).select(:id)
          relations = ::Relation.where(relation_type: %w[follows blocks]).where(from_id: mine).or(::Relation.where(relation_type: %w[follows blocks], to_id: mine))
                                .includes(from: %i[status project], to: %i[status project]).limit(LIST).to_a
          rows = relations.map do |r|
            needer, provider = r.relation_type == "follows" ? [r.from, r.to] : [r.to, r.from]
            { needer:, provider:, late: provider.due_date && needer.start_date && provider.due_date > needer.start_date }
          end
          { rows: }
        end

        # Portfolios

        def load_strategic_goals(user, _today, _team)
          p = portfolio(user)
          return { context: nil } unless p

          { context: p, list: PortfoliosPage.send(:goal_tree, user, { p.name => { id: p.id } })[p.name].to_a.first(4) }
        end

        def load_portfolio_backlog(user, _today, _team)
          p = portfolio(user)
          return { context: nil } unless p

          rows = ProjectRows.build(ProjectRows.load(user:, archived: false))[:rows].index_by { |r| r[:id] }
          list = p.descendants.where(active: true).order(:lft).to_a.select { |c| rows[c.id] }
          { context: p, rows: list.first(8).map { |c| { project: c, row: rows[c.id], depth: c.ancestors.where.not(id: p.self_and_ancestors.select(:id)).count } }, total: list.length }
        end

        def load_portfolio_kanban(user, _today, _team)
          p = portfolio(user)
          return { context: nil } unless p

          items = ::WorkPackage.visible(user).where(project_id: scope_of(p)).joins(:type).where(types: { name: EPIC + %w[Feature] })
                               .includes(:status, :type, :project).order(:id).to_a
          { context: p, columns: columns(items) }
        end

        def columns(items)
          order = AgilePages.status_order
          items.group_by { |wp| wp.status&.name.to_s }.sort_by { |name, _| order.index(name) || order.length }
               .map { |name, list| { status: name, count: list.length, items: list.first(3) } }.first(5)
        end

        def load_lean_budget(user, today, _team)
          p = portfolio_with_lean(user, today.year)
          return { context: nil } unless p

          lean = MoneyPages.lean(p, user, year: today.year)
          { context: p, lean: lean[:lean], rows: lean[:rows].flat_map { |g| g[:trains] }.first(LIST) }
        end

        def load_guardrails(user, today, _team)
          p = portfolio_with_lean(user, today.year)
          return { context: nil } unless p

          lean = MoneyPages.lean(p, user, year: today.year)
          { context: p, rows: lean[:rows].map { |g| { label: g[:guardrail].label, amount: g[:guardrail].amount.to_f, spent: g[:spent] } } }
        end

        def load_flow_metrics(user, _today, _team)
          p = portfolio(user)
          return { context: nil } unless p

          trains = p.descendants.where(active: true).to_a.select { |c| PiPages.train?(c) }
          teams = trains.flat_map { |t| PiPages.teams(t) }.uniq.map { |team| PiPages.send(:team_card, team, user) }
          objectives = trains.flat_map { |t| PiPages.train_objectives(t, user) }
          features = ::WorkPackage.visible(user).where(project_id: scope_of(p)).joins(:type).where(types: { name: FEATURES }).includes(:status).to_a
          flow = ValueStreams.flow(teams:, objectives:, features: features.map { |wp| { started: wp.status && wp.status.name != "New", closed: wp.status&.is_closed } })
          { context: p, flow:, done: features.count { |wp| wp.status&.is_closed }, total: features.length }
        end

        def load_epics(user, _today, _team)
          p = portfolio(user)
          scope = ::WorkPackage.visible(user).joins(:type).where(types: { name: EPIC })
          scope = scope.where(project_id: scope_of(p)) if p
          items = scope.includes(:status, :assigned_to, :project).order(:id).limit(8).to_a
          { context: p, items:, labels: ValueStreams.work_values(items.map(&:id)) }
        end

        # Release trains

        def load_pi_objectives(user, _today, _team)
          t = train_with(user) { |c| objectives?(c) }
          t ? { context: t, objectives: PiPages.train_objectives(t, user).first(LIST) } : { context: nil }
        end

        def load_pi_features(user, today, _team)
          t = train(user)
          return { context: nil } unless t

          pi = ::Planniq::ProgramIncrement.current_for(t, today:)
          iterations = pi ? pi.iteration_list : []
          features = PiPages.send(:features, user, scope_of(t), pi, iterations, types: FEATURES)
          { context: t, pi:, features: features.first(8) }
        end

        def load_train_teams(user, _today, _team)
          t = train(user)
          t ? { context: t, cards: PiPages.teams(t).map { |team| PiPages.send(:team_card, team, user) } } : { context: nil }
        end

        def load_pi_roadmap(user, _today, _team)
          t = train(user)
          return { context: nil } unless t

          pis = ::Planniq::ProgramIncrement.where(project: t).order(:start_date).to_a.last(4)
          work = ::WorkPackage.visible(user).where(project_id: scope_of(t)).joins(:type).where(types: { name: EPIC + FEATURES })
                              .where.not(due_date: nil).includes(:status, :type).order(:due_date).to_a
          { context: t, columns: pis.map { |pi| { pi:, items: work.select { |wp| (pi.start_date..pi.end_date).cover?(wp.due_date) }.first(4) } } }
        end

        def load_pi_planner(user, _today, _team)
          t = train_with(user) { |c| dependencies?(c) }
          t ? { context: t, dependencies: PiPages.send(:dependencies, user, scope_of(t)).first(LIST) } : { context: nil }
        end

        # Project control

        def load_phases(user, today, _team)
          p = phased(user)
          return { context: nil } unless p

          phases = ::Project::Phase.where(project: p, active: true).includes(:definition).sort_by { |ph| LifeCycle.order_key(ph) }.map do |ph|
            { name: ph.definition.name, start: ph.start_date, finish: ph.finish_date, gate: ph.definition.finish_gate ? ph.definition.finish_gate_name : nil }
          end
          { context: p, phases:, current: LifeCycle.current(phases, today:), way: WaysOfWorking.way(Attributes.value_key(p, :way)) }
        end

        def waterfall(user, today)
          p = staged(user)
          p ? { context: p, w: WaterfallPages.load(p, user, today:) } : { context: nil }
        end

        def load_stages(user, today, _team) = waterfall(user, today)
        def load_earned_value(user, today, _team) = waterfall(user, today)
        def load_tolerances(user, today, _team) = waterfall(user, today)
        def load_work_packages(user, today, _team) = waterfall(user, today)
        def load_project_board(user, today, _team) = waterfall(user, today)

        def load_risks(user, _today, _team)
          p = context(user, %i[project subproject program]) do |c|
            ::WorkPackage.where(project: c).joins(:type, :status).where(types: { name: %w[Risk Issue] }, statuses: { is_closed: false }).exists?
          end
          return { context: nil } unless p

          lists = DecidePages.logs(p, user)[:lists]
          rows = (lists["risks"] + lists["issues"]).reject { |r| r[:wp].status&.is_closed }
          # Decide.rating gives { score:, level: }; the widget shows the score.
          rows = rows.map { |r| r.merge(rating: r[:rating].is_a?(Hash) ? r[:rating][:score] : r[:rating]) }
          { context: p, rows: rows.sort_by { |r| -r[:rating].to_i }.first(LIST), total: rows.length }
        end

        # Projects

        def load_project_requests(user, _today, _team)
          rows = ProjectRows.build(ProjectRows.load(user:, archived: false))[:rows].select { |r| r[:status_key] == :requested }
          { rows: rows.first(LIST), total: rows.length }
        end

        def load_members(user, _today, _team)
          p = my_project(user)
          return { context: nil } unless p

          members = ::Member.where(project: p, entity_id: nil).includes(:principal, :roles).to_a.select { |m| m.principal.is_a?(::User) }
          { context: p, members: members.first(8), total: members.length }
        end

        # Planning

        def load_board(user, _today, _team)
          p = my_project(user)
          return { context: nil } unless p

          items = open_work(user).where(project: p).includes(:status, :type, :assigned_to).order(:id).to_a
          { context: p, columns: columns(items) }
        end

        def load_roadmap(user, today, _team)
          p = my_project(user)
          return { context: nil } unless p

          versions = ::Version.where(project: p).order(:effective_date).to_a.reject { |v| v.effective_date && v.effective_date < today - 30 }
          milestones = ::WorkPackage.visible(user).where(project: p).joins(:type).where(types: { is_milestone: true }).where(due_date: (today - 30)..)
                                    .includes(:status).order(:due_date).to_a
          rows = versions.map { |v| { name: v.name, date: v.effective_date, kind: :version, percent: v.completed_percent.to_i, url: [:version, v] } } +
                 milestones.map { |m| { name: m.subject, date: m.due_date, kind: :milestone, done: m.status&.is_closed, url: [:wp, m] } }
          { context: p, rows: rows.sort_by { |r| r[:date] || Date.new(9999) }.first(8) }
        end

        def load_timelines(user, today, _team)
          ids = ids_of(user)
          rows = ProjectRows.build(ProjectRows.load(user:, archived: false))[:rows].select { |r| ids.include?(r[:id]) }
          starts = ::WorkPackage.where(project_id: ids).group(:project_id).minimum(:start_date)
          ends = ::WorkPackage.where(project_id: ids).group(:project_id).maximum(:due_date)
          bars = rows.filter_map do |r|
            from = starts[r[:id]]
            to = (Date.parse(r[:finish_sort].to_s) rescue nil)
            to = ends[r[:id]] if to.nil? || to.year > 2100
            { row: r, from:, to: } if from && to && to >= from
          end.first(8)
          first = [bars.map { |b| b[:from] }.min || today, today - 30].min
          last = [bars.map { |b| b[:to] }.max || today, today + 30].max
          { bars:, first:, last:, today: }
        end

        def load_team_capacity(user, today, _team)
          data = ResourcesPage.load(user, from: today)
          people = data[:people].map { |p| { user: p[:user], week: p[:weeks].first } }.select { |p| p[:week] }
          { people: people.sort_by { |p| [p[:week][:over] ? 0 : 1, -(p[:week][:allocated].to_f / [p[:week][:capacity].to_f, 1].max)] }.first(LIST),
            over: data[:over], total: people.length }
        end

        def load_calendar(user, today, _team)
          month = today.beginning_of_month
          first = month.beginning_of_week
          last = month.end_of_month.end_of_week
          items = ::WorkPackage.visible(user).where(project_id: ids_of(user), due_date: first..last)
                               .includes(:type).order(:due_date).to_a.group_by(&:due_date)
          { month:, days: (first..last).to_a, items:, today: }
        end

        # Time and budgets

        def load_log_time(user, today, _team)
          week = Home.week(today)
          entries = ::TimeEntry.where(user:, spent_on: week.first..week.last).includes(:entity, :project).order(spent_on: :desc, created_at: :desc).to_a
          { latest: entries.first(3), total: entries.sum { |e| e.hours.to_f } }
        end

        def load_budget_per_project(user, today, _team)
          ids = ids_of(user)
          lines = MoneyPages.finances(user, year: today.year)[:lines]
          mine = lines.select { |l| ids.include?(l[:id]) }.presence || lines
          { lines: mine.sort_by { |l| -l[:budget].to_f }.first(LIST) }
        end

        # Collaborate

        def load_wiki_page(user, _today, _team)
          pages = ::WikiPage.joins(:wiki).where(wikis: { project_id: ids_of(user) }).includes(wiki: :project).to_a
          page = pages.find { |pg| pg.title.to_s.match?(/agreement|afspra/i) } || pages.max_by(&:updated_at)
          page ? { context: page.wiki.project, page:, text: page.text.to_s } : { context: nil }
        end
      end
    end
  end
end
