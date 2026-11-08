# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Value streams as labels (change value-streams, ADRs 0014, 0028; OpValueStream*): one list of labels as a project
    # attribute for trains and a work item field for epics and features, kept in step; a value stream's page is the
    # portfolio's work filtered on the label. Nothing else is stored per value stream. The helpers at the top are
    # plain Ruby; the rest needs Rails.
    module ValueStreams
      NAME = "Value stream"
      # The labels of the twin's organisations; an administrator may add more to either field.
      LABELS = ["Digital workplace", "Citizen services", "Grid and infrastructure", "Corporate services", "Customs for traders",
                "Health data for citizens"].freeze
      TABS = %w[overview work_items boards backlogs roadmaps].freeze
      # The board of a value stream names its columns by the steps of the portfolio kanban (OpValueStreamBoards).
      BOARD_STEPS = { "New" => "Backlog", "Needs clarification" => "Analyzing", "In development" => "Implementing",
                      "In review" => "Validating", "Closed" => "Done" }.freeze
      # A value stream is a label, not a project: its views open in the portfolio, under the portfolio's menu
      # (OpValueStream, ADR 0039). Each view is the portfolio's own menu item, filtered on the label.
      MENU = { "overview" => "overview", "work_items" => "work_packages", "boards" => "boards", "backlogs" => "backlogs",
               "roadmaps" => "gantt" }.freeze
      # The modules a portfolio needs so the views of its labels show in its menu.
      PORTFOLIO_MODULES = %w[work_package_tracking board_view backlogs gantt budgets].freeze
      LABELLED_TYPES = %w[Epic Feature Capability Enabler].freeze
      WORK_TYPES = ["Goal", "Key result", "Epic", "Capability", "Feature", "Enabler", "Risk"].freeze
      # The label's work items in the sections OpValueStreamWorkItems shows, with the filter pill of each.
      SECTIONS = { "goals" => ["Goal", "Key result"], "epics" => %w[Epic Capability Feature Enabler], "risks" => ["Risk"] }.freeze

      class << self
        def key(label) = label.to_s.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")

        # A label's flow over its trains (OpValueStream): the velocity of its teams added up, the business value its
        # trains delivered of what they committed, and how many of its features are in progress.
        # teams: [{ velocity: }], objectives: [{ committed:, planned:, actual: }], features: [{ started:, closed: }].
        def flow(teams:, objectives:, features:)
          { velocity: teams.filter_map { |t| t[:velocity] }.sum.round, predictability: Pi.predictability(objectives),
            load: features.count { |f| f[:started] && !f[:closed] } }
        end

        # A train's progress in its PI: features done of the features planned in it, in percent; nil without any.
        def progress(features)
          features.empty? ? nil : 100 * features.count { |f| f[:closed] } / features.length
        end

        # The section of a work item's type, or nil.
        def section_of(type) = SECTIONS.find { |_, types| types.include?(type.to_s) }&.first

        # The portfolio menu item a view of the label lights up.
        def menu_item(tab) = (MENU[tab.to_s] || MENU["overview"]).to_sym

        # The label a train's note names: "value stream Digital workplace · 2 teams" gives "Digital workplace".
        def from_note(text)
          text.to_s[/value stream ([^·\n]+?)\s*(?:·|\z|\n)/, 1]&.strip
        end

        # Both fields, made when missing, with every label of the other and of LABELS. Safe to run again.
        def seed!
          settings = Attributes.read
          section = ::ProjectCustomFieldSection.find_by(id: settings["section"])
          project_field = ::ProjectCustomField.find_by(id: settings["stream_field"]) ||
                          ::ProjectCustomField.create!(name: NAME, field_format: "list", is_for_all: true, is_required: false,
                                                       multi_value: false, admin_only: false, project_custom_field_section: section)
          work_field = ::WorkPackageCustomField.find_by(id: settings["stream_wp_field"]) ||
                       ::WorkPackageCustomField.find_by(name: NAME, field_format: "list") ||
                       ::WorkPackageCustomField.create!(name: NAME, field_format: "list", is_for_all: true, is_required: false, is_filter: true)
          labels = (LABELS + project_field.custom_options.pluck(:value) + work_field.custom_options.pluck(:value)).uniq
          [project_field, work_field].each do |field|
            labels.each_with_index { |value, i| field.custom_options.find_or_create_by!(value:) { |o| o.position = i + 1 } }
          end
          missing = ::TypeVariant.where.not(id: work_field.type_variant_ids).to_a
          work_field.type_variants << missing if missing.any?
          settings["stream_field"] = project_field.id
          settings["stream_wp_field"] = work_field.id
          Setting.plugin_openproject_planniq = settings
          settings
        end

        # { project_id => label } of the projects that carry one.
        def project_values(ids, settings = Attributes.read)
          values(settings["stream_field"], "Project", ids)
        end

        # { work_package_id => label }.
        def work_values(ids, settings = Attributes.read)
          values(settings["stream_wp_field"], "WorkPackage", ids)
        end

        # Every label with its trains: [{ label:, key:, trains: [projects] }], the labels in use first.
        def list(user)
          settings = Attributes.read
          projects = ::Project.visible(user).active.to_a
          by_label = project_values(projects.map(&:id), settings)
          labels = (by_label.values.uniq + options(settings["stream_field"])).uniq
          labels.map { |label| { label:, key: key(label), trains: projects.select { |p| by_label[p.id] == label } } }
        end

        def find(user, key_param) = list(user).find { |s| s[:key] == key_param.to_s }

        # The label's trains with everything under them, the portfolio they sit in, its goals, and per tab the work.
        def load(user, stream, tab)
          trains = stream[:trains]
          scope = trains.flat_map { |t| [t.id] + t.descendants.where(active: true).pluck(:id) }.uniq
          portfolio = trains.filter_map { |t| t.ancestors.find { |a| a.workspace_type.to_s == "portfolio" } }.first
          labelled = labelled_work(user, scope, stream[:label])
          data = { stream:, trains: trains.map { |t| PiPages.send(:team_card, t, user).merge(pi: ::Planniq::ProgramIncrement.current_for(t)) },
                   teams: trains.flat_map { |t| PiPages.teams(t) }.uniq, portfolio:, tab:,
                   goals: portfolio ? PortfoliosPage.send(:goal_tree, user, { portfolio.name => { id: portfolio.id } })[portfolio.name] || [] : [],
                   epics: labelled.select { |wp| wp.type&.name == "Epic" } }
          data[:wsjf] = wsjf(labelled.map(&:id))
          data[:train_of] = trains.flat_map { |t| PiPages.send(:scope_ids, t).map { |id| [id, t] } }.to_h
          case tab
          when "overview" then data.merge!(overview(user, stream, trains, portfolio, labelled))
          when "work_items" then data[:work] = work_items(user, scope, labelled, portfolio)
          when "boards" then data[:cards] = cards(labelled, data[:train_of])
          when "backlogs"
            open = labelled.reject { |wp| wp.status&.is_closed }
            data[:backlog] = open.select { |wp| %w[Feature Enabler Capability].include?(wp.type&.name) }.sort_by { |wp| [wp.position || 1_000_000, wp.id] }
            data[:epic_backlog] = open.select { |wp| wp.type&.name == "Epic" }.sort_by { |wp| [-(data[:wsjf][wp.id] || -1), wp.id] }
            data[:wsjf_parts] = DecidePages.send(:wsjf_values, data[:epic_backlog].map(&:id), Attributes.read)
          when "roadmaps"
            data[:roadmap] = roadmap(trains, labelled)
            data[:milestones] = milestones(user, portfolio, trains)
          end
          data
        end

        # A portfolio's own Overview (OpPortfolioPage, 8 November 2026): what a value stream page showed, for the whole
        # portfolio. Its trains with their value stream label, the teams under them, its epics ranked by WSJF, and the
        # flow. A value stream is only a label on trains and epics; it has no page of its own.
        def portfolio_overview(user, portfolio)
          below = portfolio.descendants.where(active: true).to_a
          trains = below.select { |p| PiPages.train?(p) }
          scope = [portfolio.id] + below.map(&:id)
          labelled = ::WorkPackage.visible(user).where(project_id: scope).joins(:type).where(types: { name: LABELLED_TYPES })
                                  .includes(:type, :status, :project, :assigned_to, :parent).to_a
          stream = { label: nil, key: nil, trains: }
          data = { stream:, portfolio:, tab: "overview", trains: trains.map { |t| PiPages.send(:team_card, t, user) },
                   epics: labelled.select { |wp| wp.type&.name == "Epic" }, wsjf: wsjf(labelled.map(&:id)),
                   labels: project_values(trains.map(&:id)), epic_labels: work_values(labelled.map(&:id)) }
          data.merge(overview(user, stream, trains, portfolio, labelled))
        end

        # The value streams of a portfolio, as SAFe's portfolio canvas lists them (OpPortfolioPage): per label its
        # trains under the portfolio, its guardrail of the lean budget with what it spent, its epics and its flow.
        def portfolio_streams(user, portfolio)
          below = portfolio.descendants.where(active: true).pluck(:id)
          list(user).filter_map do |s|
            trains = s[:trains].select { |t| below.include?(t.id) }
            next if trains.empty?

            scope = trains.flat_map { |t| [t.id] + t.descendants.where(active: true).pluck(:id) }.uniq
            labelled = labelled_work(user, scope, s[:label])
            o = overview(user, s.merge(trains:), trains, portfolio, labelled)
            { label: s[:label], trains:, guardrail: o[:guardrail], flow: o[:flow],
              epics: labelled.count { |wp| wp.type&.name == "Epic" }, implementing: labelled.count { |wp| wp.type&.name == "Epic" && !wp.status&.is_closed && wp.status&.name.to_s =~ /develop|implement/i } }
          end
        end

        private

        def values(field_id, type, ids)
          return {} if field_id.blank? || ids.empty?

          field = ::CustomField.find_by(id: field_id)
          return {} unless field

          options = field.custom_options.pluck(:id, :value).to_h
          ::CustomValue.where(customized_type: type, customized_id: ids, custom_field_id: field_id).where.not(value: [nil, ""])
                       .pluck(:customized_id, :value).to_h { |id, value| [id, options[value.to_i] || value] }
        end

        def options(field_id)
          field_id.present? ? ::CustomField.find_by(id: field_id)&.custom_options&.order(:position)&.pluck(:value).to_a : []
        end

        # What the overview shows beside the goals (OpValueStream): per train its status, PI progress, predictability
        # and share of the guardrail; the teams as cards; the label's guardrail; the hierarchy; and the flow.
        def overview(user, stream, trains, portfolio, labelled)
          rows = trains.map do |train|
            scope = PiPages.send(:scope_ids, train)
            pi = ::Planniq::ProgramIncrement.current_for(train)
            in_pi = labelled.select { |wp| scope.include?(wp.project_id) && %w[Feature Enabler Capability].include?(wp.type&.name) }
            in_pi = in_pi.select { |wp| wp.due_date && (pi.start_date..pi.end_date).cover?(wp.due_date) } if pi
            objectives = PiPages.send(:objectives, user, scope)
            { train:, pi:, status: train.status_code, teams: PiPages.teams(train), objectives:,
              progress: progress(in_pi.map { |wp| { closed: wp.status&.is_closed } }) }
          end
          teams = rows.flat_map { |r| r[:teams].map { |team| PiPages.send(:team_card, team, user).merge(train: r[:train]) } }.uniq { |c| c[:team].id }
          lean = portfolio && MoneyPages.lean(portfolio, user, year: Date.today.year)
          guardrail = lean && lean[:rows].find { |g| g[:guardrail].label == stream[:label] }
          shares = guardrail ? guardrail[:trains].to_h { |t| [t[:train].id, t] } : {}
          features = labelled.select { |wp| %w[Feature Enabler].include?(wp.type&.name) }
          { train_rows: rows.map { |r| r.merge(money: shares[r[:train].id]) }, team_cards: teams, guardrail:,
            flow: flow(teams:, objectives: rows.flat_map { |r| r[:objectives] },
                       features: features.map { |wp| { started: wp.status && !%w[New].include?(wp.status.name), closed: wp.status&.is_closed } }),
            lead: portfolio && (id = Attributes.lead_id(portfolio)) && ::User.find_by(id:) }
        end

        # { work_package_id => WSJF } of the label's work, where all four parts are filled.
        def wsjf(ids)
          DecidePages.send(:wsjf_values, ids, Attributes.read).transform_values { |v| Decide.wsjf(v[:value], v[:time], v[:risk], v[:size]) }.compact
        rescue StandardError
          {}
        end

        # The epics, features and capabilities of the label: those in its trains and teams that carry no other
        # label, and those elsewhere that carry this one.
        def labelled_work(user, scope, label)
          settings = Attributes.read
          base = ::WorkPackage.visible(user).joins(:type).where(types: { name: LABELLED_TYPES })
          inside = base.where(project_id: scope).pluck(:id)
          tagged = base.where(id: ::CustomValue.where(customized_type: "WorkPackage", custom_field_id: settings["stream_wp_field"])
                                              .where.not(value: [nil, ""]).select(:customized_id)).pluck(:id)
          labels = work_values((inside + tagged).uniq, settings)
          ids = inside.reject { |id| labels[id] && labels[id] != label } + tagged.select { |id| labels[id] == label }
          ::WorkPackage.where(id: ids.uniq).includes(:type, :status, :project, :assigned_to, :parent).to_a
        end

        def work_items(user, scope, labelled, portfolio)
          extra = ::WorkPackage.visible(user).where(project_id: ([portfolio&.id] + scope).compact).joins(:type).where(types: { name: ["Goal", "Key result", "Risk"] })
                               .includes(:type, :status, :project, :assigned_to, :parent).to_a
          (extra + labelled).uniq.group_by { |wp| wp.type&.name }.sort_by { |type, _| WORK_TYPES.index(type) || 99 }
        end

        def cards(labelled, train_of = {})
          labelled.map do |wp|
            Agile::Card.new(id: wp.id, subject: wp.subject, type: wp.type&.name, status: wp.status&.name, closed: wp.status&.is_closed,
                            project_id: wp.project_id, project_name: wp.project&.name, assignee_id: wp.assigned_to_id,
                            assignee_name: wp.assigned_to&.name, due: wp.due_date, train: train_of[wp.project_id]&.name)
          end
        end

        # The milestones of the portfolio and of each train, with a date, for the roadmap: { portfolio: [], trains: { id => [] } }.
        def milestones(user, portfolio, trains)
          types = ::Type.where(is_milestone: true).select(:id)
          scope = ::WorkPackage.visible(user).where(type_id: types).where.not(due_date: nil).order(:due_date)
          { portfolio: portfolio ? scope.where(project: portfolio).to_a : [],
            trains: trains.to_h { |train| [train.id, scope.where(project: train).to_a] } }
        end

        # The label's work by PI of its trains: [{ train:, pi:, iterations: [{ name:, items: }] }].
        def roadmap(trains, labelled)
          trains.flat_map do |train|
            ::Planniq::ProgramIncrement.where(project: train).order(:start_date).map do |pi|
              its = pi.iteration_list
              { train:, pi:, iterations: its.map { |it| it.merge(items: labelled.select { |wp| wp.due_date && Pi.iteration_of(wp.due_date, [it]) }) } }
            end
          end
        end
      end
    end
  end
end
