# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Planniq's Portfolios page and a portfolio's own page (change portfolios, ADRs 0014, 0017, 0028, 0037;
    # OpPortfolios, OpPortfolioPage*, OpEcPortfolios, OpEcDc). The rows are Projects' rows, so groups, IDs and
    # hierarchy match Projects; planniq adds the budget of OpenProject's Budgets module, the ways of working an item
    # holds, its goals and, for a portfolio, its decisions. OpenProject's own portfolio list needs the Enterprise
    # token, so the page has its own address. Needs Rails, apart from the plain helpers at the top.
    module PortfoliosPage
      TABS = %w[all goals kanban trains programs].freeze
      TRAINS = %i[solution_train release_train].freeze
      GOAL = "Goal"
      KEY_RESULT = "Key result"
      DECISION_TYPES = ["Decision", "Change request", "Sprint change", "Request"].freeze

      class << self
        # The ways of working under each row: its own and those of everything below it, in the order first seen.
        # rows in tree order with :level and :way. Plain Ruby.
        def ways_below(rows)
          rows.each_with_index.to_h do |row, i|
            below = rows.drop(i + 1).take_while { |r| r[:group] == row[:group] && r[:level] > row[:level] }
            [row[:id], ([row[:way]] + below.map { |r| r[:way] }).compact.uniq]
          end
        end

        # Row keys of the items that have rows under them: the backlog starts with them folded. Plain Ruby.
        def folded(rows)
          rows.each_cons(2).filter_map { |a, b| "r-#{a[:id]}" if b[:level] > a[:level] && a[:level].zero? }
        end

        # { spent:, budget:, share: } of a project's budgets and those under it, or nil without any. Plain Ruby
        # over { project_id => [budget, spent] }.
        def money(ids, by_project)
          pairs = ids.filter_map { |id| by_project[id] }
          return nil if pairs.empty?

          budget = pairs.sum { |b, _| b.to_f }
          spent = pairs.sum { |_, s| s.to_f }
          { budget:, spent:, share: budget.positive? ? (spent / budget * 100).round : 0 }
        end

        # Each row's value stream: its own label, or that of the item it sits under (a team under its train). Rows in
        # tree order with :level; labels { project id => label }. Plain Ruby.
        def streams_of(rows, labels)
          path = []
          rows.to_h do |row|
            path = path.first(row[:level].to_i)
            path[row[:level].to_i] = labels[row[:id]] || path.compact.last
            [row[:id], path.compact.last]
          end
        end

        # The rows regrouped by value stream (OpPortfolios, Group by: Value stream): the labels in their order, then the
        # items without one; within a label the portfolio order stays. Plain Ruby.
        def by_stream(rows, streams, none:)
          order = rows.map { |r| streams[r[:id]] }.compact.uniq + [nil]
          rows.each_with_index.sort_by { |r, i| [order.index(streams[r[:id]]), i] }.map { |r, _| r.merge(group: streams[r[:id]] || none) }
        end

        # { kind:, meta: } of a value stream's grey bar: its trains and what it spent of its guardrails, from the lean
        # budget of each portfolio it is in.
        def stream_group(user, name, none, portfolios, rows)
          list = rows.select { |r| r[:group] == name }
          trains = list.count { |r| TRAINS.include?(r[:kind]) }
          return { kind: nil, meta: nil } if name == none

          spent = amount = 0.0
          portfolios.each_value do |g|
            lean = (MoneyPages.lean(::Project.find(g[:id]), user, year: Date.today.year) rescue nil) || next
            lean[:rows].select { |x| x[:guardrail].label == name }.each { |x| spent += x[:spent].to_f; amount += x[:guardrail].amount.to_f }
          end
          { kind: :value_stream, trains:, spent:, amount: }
        end

        def load(user:, tab:, view: nil, all: false, group_by: "portfolio", none: "No value stream")
          built = ProjectRows.build(ProjectRows.load(user:, archived: false, all:))
          groups = built[:groups].reject { |name, _| name == ProjectRows::NO_PORTFOLIO }
          rows = built[:rows].select { |row| groups.key?(row[:group]) }
          sizes = rows.group_by { |row| row[:group] }.transform_values(&:length)
          order = sizes.keys.sort_by { |name| [-sizes[name], name] }
          groups = groups.sort_by { |name, _| order.index(name) || order.length }.to_h
          rows = rows.each_with_index.sort_by { |row, index| [order.index(row[:group]), index] }.map(&:first)
          descendants = descendants_of(rows)
          budgets = budgets_by_project(rows.map { |r| r[:id] } + groups.values.map { |g| g[:id] })
          goals = goals_of(user, groups.values.map { |g| g[:id] } + rows.map { |r| r[:id] })
          ways = ways_below(rows)
          streams = streams_of(rows, defined?(ValueStreams) ? ValueStreams.project_values(rows.map { |r| r[:id] }) : {})
          rows = rows.map do |row|
            ids = [row[:id]] + descendants[row[:id]].to_a
            row.merge(ways: ways[row[:id]], money: money(ids, budgets), goals: ids.flat_map { |id| goals[id].to_a }.map(&:last).uniq.length,
                      facets: row[:facets].to_h.merge("Value stream" => streams[row[:id]] || none))
          end
          by_portfolio = groups
          if group_by == "value_stream"
            rows = by_stream(rows, streams, none:)
            groups = rows.map { |r| r[:group] }.uniq.to_h { |name| [name, stream_group(user, name, none, by_portfolio, rows)] }
          end
          {
            tab:, groups:, rows:, folded: folded(rows), group_by:, goal_count: by_portfolio.values.sum { |g| goals[g[:id]].to_a.length },
            requests: built[:rows].select { |row| row[:status_key] == :requested },
            goals: tab == "goals" ? goal_tree(user, by_portfolio) : nil,
            trains: rows.select { |row| TRAINS.include?(row[:kind]) },
            programs: rows.select { |row| row[:kind] == :program },
            by_dg: dg_groups(rows, by_portfolio),
            kanban: tab == "kanban" ? kanban(user, by_portfolio, rows, view:) : nil
          }
        end

        # The portfolio kanban across trains (change trains-and-pi, OpEcBoards): the epics of every portfolio and what
        # is under it, as cards with their portfolio, on a status board with WIP limits.
        # The saved views of the portfolio kanban (OpPortfolios). Classic work is everything in a way that is not agile.
        BLOCKED = ["At risk", "On hold"].freeze

        def kanban(user, groups, rows, view: nil)
          ids = groups.values.map { |g| g[:id] } + rows.map { |r| r[:id] }
          group_of = rows.to_h { |r| [r[:id], r[:group]] }.merge(groups.to_h { |name, g| [g[:id], name] })
          epics = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { name: "Epic" }).includes(:status, :type, :project, :assigned_to)
                       .to_a
          kanban_view(epics, user, rows, view).map do |wp|
            Agile::Card.new(id: wp.id, subject: wp.subject, type: wp.type&.name, status: wp.status&.name, closed: wp.status&.is_closed,
                            project_id: wp.project_id, project_name: wp.project&.name, portfolio: group_of[wp.project_id],
                            assignee_id: wp.assigned_to_id, assignee_name: wp.assigned_to&.name, due: wp.due_date)
          end
        end

        def kanban_view(epics, user, rows, view)
          case view
          when "mine" then epics.select { |wp| wp.assigned_to_id == user.id }
          when "high"
            values = DecidePages.send(:wsjf_values, epics.map(&:id), Attributes.read)
            epics.select { |wp| (v = values[wp.id]) && Decide.wsjf(v[:value], v[:time], v[:risk], v[:size]).to_f >= 10 }
          when "blocked" then epics.select { |wp| BLOCKED.include?(wp.status&.name) }
          when "classic"
            ways = rows.to_h { |r| [r[:id], r[:way]] }
            epics.select { |wp| ways[wp.project_id].present? && !WaysOfWorking.agile?(ways[wp.project_id]) }
          else epics
          end
        end

        # A portfolio's own page: purpose, owner, ways of working, budget, goals, items and its board's decisions.
        def portfolio(project, user)
          rows = ProjectRows.build(ProjectRows.load(user:, archived: false))[:rows].select { |row| row[:group] == project.name }
          descendants = descendants_of(rows)
          ids = rows.map { |r| r[:id] }
          budgets = budgets_by_project(ids + [project.id])
          milestones = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { is_milestone: true })
                                    .where(due_date: Date.today..).order(:due_date).pluck(:project_id, :subject, :due_date)
                                    .group_by(&:first)
          items = rows.select { |row| row[:level].zero? }.map do |row|
            under = [row[:id]] + descendants[row[:id]].to_a
            next_milestone = under.filter_map { |id| milestones[id]&.first }.min_by(&:last)
            row.merge(money: money(under, budgets), next: next_milestone && { subject: next_milestone[1], due: next_milestone[2] })
          end
          settings = Attributes.read
          lead = Attributes.lead_id(project, settings)
          {
            project:, lead: lead && ::User.find_by(id: lead), status: project.status_code,
            manager: ::User.find_by(id: Attributes.stored(project, :manager, settings)),
            next_board: Attributes.stored(project, :next_board, settings)&.to_date,
            ways: rows.filter_map { |r| r[:way] }.tally.sort_by { |_, n| -n },
            money: money([project.id] + ids, budgets), items:, item_count: rows.length,
            goals: goal_tree(user, { project.name => { id: project.id } })[project.name] || [],
            decisions: decisions(user, [project.id] + ids, rows),
            ways_page: project.wiki&.pages&.where("title LIKE ?", "#{OnboardingPages::WAYS}%")&.first&.slug
          }
        end

        private

        # { project_id => [ids of every row under it] } from rows in tree order.
        def descendants_of(rows)
          rows.each_with_index.to_h do |row, i|
            [row[:id], rows.drop(i + 1).take_while { |r| r[:group] == row[:group] && r[:level] > row[:level] }.map { |r| r[:id] }]
          end
        end

        def budgets_by_project(ids)
          MoneyPages.figures(ids.uniq).transform_values { |n| [n[:budget], n[:spent]] }
                    .select { |_, (budget, spent)| budget.positive? || spent.positive? }
        rescue StandardError => e
          Rails.logger.warn("[openproject-planniq] Portfolio budgets: #{e.class}: #{e.message}")
          {}
        end

        def goals_of(user, ids)
          own = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { name: GOAL }).pluck(:project_id, :id)
          # A goal also counts for who moves it (OpGoals): the projects linked to it.
          moved = ::Planniq::GoalLink.where(work_package_id: own.map(&:last), project_id: ids).pluck(:project_id, :work_package_id)
          (own + moved).uniq.group_by(&:first)
        end

        # { portfolio name => [{ goal:, results: [work packages], by: [project names] }] }: the goals in a portfolio's
        # project with their key results, and the projects whose work sits under them.
        def goal_tree(user, groups)
          ids = groups.values.map { |g| g[:id] }.compact
          goals = ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { name: GOAL }).includes(:status, :assigned_to).to_a
          results = ::WorkPackage.visible(user).where(parent_id: goals.map(&:id)).includes(:status, :project).to_a.group_by(&:parent_id)
          below = ::WorkPackage.visible(user).where(parent_id: results.values.flatten.map(&:id)).includes(:project).to_a.group_by(&:parent_id)
          names = groups.to_h { |name, g| [g[:id], name] }
          goals.group_by { |g| names[g.project_id] }.transform_values do |list|
            list.map do |goal|
              krs = results[goal.id] || []
              by = (krs + krs.flat_map { |kr| below[kr.id] || [] }).map { |wp| wp.project&.name }.compact.uniq - [goal.project&.name]
              { goal:, results: krs, by: }
            end
          end
        end

        # Open requests and decisions waiting in the portfolio: work items of the decision types, and requested
        # projects.
        def decisions(user, ids, rows)
          items = ::WorkPackage.visible(user).where(project_id: ids).joins(:type, :status)
                               .where(types: { name: DECISION_TYPES }, statuses: { is_closed: false })
                               .includes(:type, :project, :status).order(:due_date).limit(10).to_a
          { items:, requests: rows.select { |row| row[:status_key] == :requested } }
        end

        # The portfolios grouped by the DG that owns them (OpEcPortfolios), when the DG attribute exists:
        # [[dg, [portfolio group names]]], else nil.
        def dg_groups(_rows, groups)
          field = ::ProjectCustomField.find_by(name: Demo::DG_FIELD)
          return nil unless field

          options = field.custom_options.pluck(:id, :value).to_h
          values = ::CustomValue.where(customized_type: "Project", customized_id: groups.values.map { |g| g[:id] }, custom_field_id: field.id)
                                .pluck(:customized_id, :value).to_h
          list = groups.group_by { |_, g| options[values[g[:id]].to_i] || values[g[:id]].presence }
          return nil if list.keys.compact.empty?

          list.map { |dg, pairs| [dg, pairs.map(&:first)] }.sort_by { |dg, _| dg.to_s }
        end
      end
    end
  end
end
