# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The rows of the Projects list as the twin's OpProjects draws them (change projects-list, ADR 0024): grouped by
    # portfolio, each level one step in, with the label, way of working, lead, status, progress and finish of each.
    #
    # .build is plain Ruby over entries (hashes), so it is tested without Rails; .load fetches the entries from
    # OpenProject in a fixed number of queries. A portfolio is the group row, never a row; a project without a
    # portfolio sits in the group "No portfolio".
    module ProjectRows
      Entry = Struct.new(:id, :identifier, :name, :parent_id, :kind, :way, :lead_id, :lead_name, :lead_role, :members, :explanation,
                         :status, :archived, :requested, :work, :done, :closed_share, :finish, :owner, :stream, :phases, :start, :portfolio_phase, keyword_init: true)

      NO_PORTFOLIO = "Uncategorized"
      # Work item types that steer a project instead of doing its work; they do not count for its progress.
      NOT_WORK = ["Decision", "Change request", "Sprint change", "Request", "Risk", "Issue", "Goal", "Key result", "PI objective"].freeze
      LONG_LIVED_KINDS = %i[solution_train release_train scrum_team].freeze
      STATUS = { on_track: "On track", at_risk: "At risk", off_track: "Off track", not_started: "Not started",
                 finished: "Finished", discontinued: "Discontinued", requested: "Requested", archived: "Archived" }.freeze
      ATTENTION = %i[at_risk off_track].freeze
      NOT_SET = "Not set"
      NO_LEAD = "No lead"
      NO_DATE = "No date"
      # Grouped by phase (12 November 2026, ADR 0039): only classic and hybrid ways of working have phases; an agile
      # team or train has none and sits in the phase of the phased project or programme it belongs to, else apart.
      PHASED_FAMILIES = %w[Classic Hybrid].freeze
      NO_PHASES = "No phases set"
      AGILE = "Agile, no phases"
      # Grouped by portfolio phase (12 November 2026): the phases of a portfolio's own life cycle run across its
      # projects (the ministry's analysis, inventory, plan, migration, operations). A project sits in the portfolio phase
      # it starts in, unless the project attribute "Portfolio phase" names one; a team or subproject without a start
      # sits where its parent does.
      PORTFOLIO_PHASE_FIELD = "Portfolio phase"
      NO_PORTFOLIO_PHASES = "no portfolio phases"
      PHASE_NOT_SET = "Portfolio phase not set"

      class << self
        # entries: Entry or hashes. Returns { groups: { name => { id:, kind:, owner:, href: } }, rows: [...] } with
        # rows in tree order: { id:, identifier:, name:, note:, level:, group:, label:, way:, lead_name:, lead_role:,
        # status_key:, status:, progress:, progress_text:, finish:, finish_text:, finish_sort:, facets: { ... } }.
        # by: :phase groups the same rows by the phase each project is in today instead of by portfolio.
        def build(entries, by: :portfolio, today: Date.today)
          entries = entries.map { |entry| entry.is_a?(Entry) ? entry : Entry.new(**entry) }
          built = by_portfolio(entries)
          case by.to_s
          when "phase" then by_phase(entries, built[:rows], today)
          when "portfolio_phase" then by_portfolio_phase(entries, built, today)
          # Not grouped (12 November 2026): one long list in the same order, without group rows.
          when "none" then { groups: {}, rows: built[:rows].map { |row| row.merge(group: nil) } }
          else built
          end
        end

        # The phases of a portfolio in their order, with dates: [{ name:, from:, to: }].
        def portfolio_phases(entry)
          (entry&.phases || []).select { |p| p[:from] }.sort_by { |p| [p[:from], p[:position].to_i] }
        end

        # The portfolio phase a day falls in: before the first the first, after the last the last, between two the next.
        def phase_on(list, day)
          return nil if list.empty? || day.nil?

          (list.find { |p| day <= (p[:to] || p[:from]) } || list.last)[:name]
        end

        def by_portfolio_phase(entries, built, today)
          by_id = entries.to_h { |entry| [entry.id, entry] }
          tops = built[:groups].to_h { |name, info| [name, info[:id] && by_id[info[:id]]] }
          lists = tops.transform_values { |portfolio| portfolio_phases(portfolio) }
          chosen = {}
          phase_of = lambda do |row|
            return chosen[row[:id]] if chosen.key?(row[:id])

            entry = by_id[row[:id]]
            list = lists[row[:group]] || []
            names = list.map { |p| p[:name] }
            parent = entry.parent_id && by_id[entry.parent_id]
            chosen[row[:id]] =
              if list.empty? then nil
              elsif names.include?(entry.portfolio_phase.to_s) then entry.portfolio_phase
              elsif parent && parent.kind != :portfolio && (!phased?(entry) || entry.start.nil?)
                phase_of.call({ id: parent.id, group: row[:group] })
              elsif entry.start then phase_on(list, entry.start)
              else PHASE_NOT_SET
              end
          end
          keyed = built[:rows].map do |row|
            phase = phase_of.call(row)
            key = phase ? "#{row[:group]} · #{phase}" : row[:group]
            [row, key, phase]
          end
          groups = {}
          order = []
          tops.each do |name, portfolio|
            if lists[name].empty?
              order << name
              groups[name] = built[:groups][name].merge(note: portfolio ? NO_PORTFOLIO_PHASES : nil)
            else
              (lists[name].map { |p| p[:name] } + [PHASE_NOT_SET]).each do |phase|
                key = "#{name} · #{phase}"
                order << key
                groups[key] = { id: portfolio.id, kind: phase == PHASE_NOT_SET ? nil : "Phase", label: phase, owner: nil, note: name, identifier: portfolio.identifier }
              end
            end
          end
          placed = keyed.each_with_index.sort_by { |(_, key, _), i| [order.index(key) || order.length, i] }.map(&:first)
          levels = {}
          rows = placed.map do |row, key, _|
            parent = by_id[row[:id]].parent_id
            level = parent && levels.key?(parent) && levels[parent][1] == key ? levels[parent][0] + 1 : 0
            levels[row[:id]] = [level, key]
            row.merge(level:, group: key)
          end
          used = rows.map { |row| row[:group] }.uniq
          { groups: groups.select { |key, _| used.include?(key) }, rows: }
        end

        # Whether a project's way of working has phases: classic and hybrid ways, or no way set; agile ones have none,
        # and neither have trains and teams, whatever their way.
        def phased?(entry)
          return false if LONG_LIVED_KINDS.include?(entry.kind)
          return true if entry.way.nil?

          PHASED_FAMILIES.include?(WaysOfWorking.way(entry.way)&.family)
        end

        # The phase a project is in today: [name, index in its own order, position], from its phases
        # ([{ name:, from:, to:, position: }]); before the first the first, after the last the last, between two the next.
        # Phases without dates: the first. Nil for a project without phases, or one that works agile.
        def current_phase(entry, today: Date.today)
          return nil unless phased?(entry)

          list = (entry.phases || []).sort_by { |p| [p[:from] || Date.new(9999), p[:position].to_i] }
          return nil if list.empty?

          index = list.index { |p| p[:from] && p[:from] > today || p[:to] && today <= p[:to] } || (list.length - 1)
          index = 0 if list[index][:from].nil?
          [list[index][:name], index, list[index][:position].to_i]
        end

        def by_phase(entries, rows, today)
          by_id = entries.to_h { |entry| [entry.id, entry] }
          own = entries.to_h { |entry| [entry.id, current_phase(entry, today:)] }
          phase_of = lambda do |entry|
            seen = entry
            seen = by_id[seen.parent_id] while seen && own[seen.id].nil?
            seen ? own[seen.id][0] : (phased?(entry) ? NO_PHASES : AGILE)
          end
          # The phases in their order: by where they come in the projects' own order, then by their position.
          ranks = own.values.compact.group_by(&:first).transform_values { |l| [l.sum { |x| x[1] }.fdiv(l.length), l.map(&:last).min] }
          names = ranks.keys.sort_by { |name| [*ranks[name], name] }
          group_of = rows.to_h { |row| [row[:id], phase_of.call(by_id[row[:id]])] }
          order = names + [NO_PHASES, AGILE]
          placed = rows.each_with_index.sort_by { |row, i| [order.index(group_of[row[:id]]), i] }.map(&:first)
          levels = {}
          out = placed.map do |row|
            parent = by_id[row[:id]].parent_id
            level = parent && levels.key?(parent) && group_of[parent] == group_of[row[:id]] ? levels[parent] + 1 : 0
            levels[row[:id]] = level
            row.merge(level:, group: group_of[row[:id]], facets: row[:facets].merge("Phase" => group_of[row[:id]]))
          end
          used = out.map { |row| row[:group] }.uniq
          groups = order.select { |name| used.include?(name) }.to_h do |name|
            special = [NO_PHASES, AGILE].include?(name)
            [name, { id: nil, kind: special ? nil : "Phase", owner: nil, identifier: nil }]
          end
          { groups:, rows: out }
        end

        def by_portfolio(entries)
          by_id = entries.to_h { |entry| [entry.id, entry] }
          children = entries.group_by(&:parent_id)
          groups = {}
          rows = []
          portfolios, others = entries.partition { |entry| entry.kind == :portfolio }

          portfolios.sort_by { |p| p.name.to_s.downcase }.each do |portfolio|
            next if portfolio.parent_id && by_id[portfolio.parent_id]&.kind == :portfolio

            groups[portfolio.name] = { id: portfolio.id, kind: "Portfolio", owner: portfolio.owner, owner_id: portfolio.lead_id, identifier: portfolio.identifier }
            walk(children[portfolio.id] || [], 0, portfolio.name, children, rows)
          end
          loose = others.select { |entry| entry.parent_id.nil? || !by_id.key?(entry.parent_id) }
          if loose.any?
            # Work in no portfolio gathers last under Uncategorized (10 November 2026), as on Work items.
            groups[NO_PORTFOLIO] = { id: nil, kind: nil, owner: "not in a portfolio", identifier: nil }
            walk(loose, 0, NO_PORTFOLIO, children, rows)
          end
          { groups:, rows: }
        end

        # The entries of the projects a user can see (and the archived ones they may see, when asked), from
        # OpenProject's records in a fixed number of queries. Needs Rails.
        # The lists hold the projects someone is a member of, and the public ones, as OpProjects says; an administrator
        # sees the same unless they ask for all (all: true), which also brings every archived project.
        def load(user:, archived: false, all: false)
          scope = ::Project.visible(user)
          scope = scope.where(id: ::Member.where(user_id: user.id).select(:project_id)).or(scope.where(public: true)) if user.admin? && !all
          scope = scope.or(::Project.where(active: false).where(id: ::Member.where(user_id: user.id).select(:project_id))) if archived
          scope = ::Project.where(active: [true, false]) if archived && user.admin? && all
          projects = scope.order(:lft).to_a
          ids = projects.map(&:id)
          settings = Attributes.read
          values = attribute_values(ids, settings)
          leads = ::User.where(id: values.values.filter_map { |v| v[:lead] }.uniq).index_by(&:id)
          roles = lead_roles(values)
          members = ::Member.where(project_id: ids, entity_id: nil).group(:project_id).count
          work = work_by_project(ids)
          finish = finish_by_project(ids)
          requested = requested_ids(projects)
          streams = defined?(ValueStreams) ? ValueStreams.project_values(ids, settings) : {}
          phases = phases_by_project(ids, user)
          starts = ::WorkPackage.where(project_id: ids).where.not(start_date: nil).group(:project_id).minimum(:start_date)
          chosen = portfolio_phase_values(ids)

          projects.map do |project|
            v = values[project.id] || {}
            lead = leads[v[:lead]]
            kind = %w[portfolio program].include?(project.workspace_type.to_s) ? project.workspace_type.to_sym : v[:level]
            Entry.new(id: project.id, identifier: project.identifier, name: project.name, parent_id: project.parent_id,
                      kind:, way: v[:way], lead_id: lead&.id, lead_name: lead&.name, lead_role: roles[[project.id, v[:lead]]],
                      members: members[project.id].to_i, explanation: project.status_explanation,
                      status: project.status_code&.to_sym, archived: !project.active?, requested: requested.include?(project.id),
                      work: work.dig(project.id, :work), done: work.dig(project.id, :done),
                      closed_share: work.dig(project.id, :closed_share), finish: finish[project.id], owner: lead&.name,
                      stream: streams[project.id], phases: phases[project.id] || [],
                      start: [starts[project.id], *(phases[project.id] || []).filter_map { |p| p[:from] }].compact.min,
                      portfolio_phase: chosen[project.id])
          end
        end

        def label(kind)
          Hierarchy.label(kind) || "Project"
        end

        def status_key(entry)
          return :archived if entry.archived
          return :requested if entry.requested

          entry.status&.to_sym
        end

        # [percentage or nil, text]
        def progress(entry)
          return [nil, "not started yet"] if entry.requested
          return [percent(entry.done, entry.work), "#{percent(entry.done, entry.work)}%"] if entry.work.to_f.positive?
          return [(entry.closed_share * 100).round, "#{(entry.closed_share * 100).round}%"] if entry.closed_share

          [nil, "–"]
        end

        # [text, sort value, facet]
        def finish(entry)
          return ["Long-lived", "9999-12-31", "Long-lived"] if LONG_LIVED_KINDS.include?(entry.kind)
          return ["–", nil, nil] if entry.finish.nil?

          date = entry.finish
          text = "#{date.day} #{Date::ABBR_MONTHNAMES[date.month]} #{date.year}"
          [entry.requested ? "wanted #{text}" : text, date.iso8601, date.year.to_s]
        end

        def note(entry)
          members = "#{entry.members.to_i} #{entry.members.to_i == 1 ? 'member' : 'members'}"
          first = entry.explanation.to_s.gsub(/<[^>]+>/, " ").split(/\r?\n/).map(&:strip).find { |line| !line.empty? }
          # A train names its value stream (change value-streams), unless its explanation does already.
          stream = entry.stream && !first.to_s.include?("value stream") ? "value stream #{entry.stream}" : nil
          [members, stream, first].compact.join(" · ")
        end

        # The note without its people and value stream (10 November 2026): Projects shows those in Team members and
        # under Filter.
        def brief(entry)
          entry.explanation.to_s.gsub(/<[^>]+>/, " ").split(/\r?\n/).map(&:strip).find { |line| !line.empty? }.to_s
        end

        private

        def walk(entries, level, group, children, rows)
          entries.sort_by { |entry| entry.name.to_s.downcase }.each do |entry|
            next if entry.kind == :portfolio

            rows << row(entry, level, group)
            walk(children[entry.id] || [], level + 1, group, children, rows)
          end
        end

        def row(entry, level, group)
          key = status_key(entry)
          percent, progress_text = progress(entry)
          finish_text, finish_sort, finish_facet = finish(entry)
          way = entry.way && WaysOfWorking.way(entry.way)
          {
            id: entry.id, identifier: entry.identifier, name: entry.name, note: note(entry), brief: brief(entry), members: entry.members.to_i, level:, group:,
            kind: entry.kind, label: label(entry.kind), way: way&.label, way_family: way&.family,
            lead_id: entry.lead_id, lead_name: entry.lead_name, lead_role: entry.lead_role,
            status_key: key, status: key ? STATUS.fetch(key, key.to_s.tr("_", " ").capitalize) : "–",
            progress: percent, progress_text:, finish_text:, finish_sort:,
            # Every row names a value for every facet, so filtering on an empty one ("Not set") works too.
            facets: { "Way of working" => way&.label || NOT_SET, "Label" => label(entry.kind), "Lead" => entry.lead_name || NO_LEAD,
                      "Status" => (key && STATUS[key]) || NOT_SET, "Portfolio" => group, "Finishes" => finish_facet || NO_DATE }
          }
        end

        # { project_id => [{ name:, from:, to:, position: }] }: the active phases of OpenProject's project life cycle
        # the user may see.
        def phases_by_project(ids, user)
          return {} unless defined?(::Project::Phase)

          # An archived project's phases are not visible in OpenProject; the list shows the project, so its phases count too.
          archived = ::Project.where(id: ids, active: false).pluck(:id)
          found = ::Project::Phase.visible(user).where(project_id: ids).includes(:definition).to_a
          found += ::Project::Phase.active.where(project_id: archived).includes(:definition).to_a if archived.any?
          found.uniq(&:id).group_by(&:project_id).transform_values do |list|
            list.map { |p| { name: p.name, from: p.start_date, to: p.finish_date || p.start_date, position: p.position } }
          end
        rescue StandardError => e
          Rails.logger.error("[openproject-planniq] Project phases: #{e.class}: #{e.message}")
          {}
        end

        # { project_id => name }: the project attribute "Portfolio phase", when an administrator made one (a list or text).
        def portfolio_phase_values(ids)
          field = ::ProjectCustomField.find_by(name: PORTFOLIO_PHASE_FIELD)
          return {} unless field

          options = field.field_format == "list" ? ::CustomOption.where(custom_field_id: field.id).pluck(:id, :value).to_h { |id, v| [id.to_s, v] } : {}
          ::CustomValue.where(customized_type: "Project", customized_id: ids, custom_field_id: field.id).where.not(value: [nil, ""])
                       .pluck(:customized_id, :value).to_h { |id, value| [id, options[value.to_s] || value.to_s] }
        rescue StandardError => e
          Rails.logger.error("[openproject-planniq] Portfolio phase: #{e.class}: #{e.message}")
          {}
        end

        # { project_id => { level:, way:, lead: } } from the custom values of planniq's three attributes.
        def attribute_values(ids, settings)
          fields = { settings["level_field"] => :level, settings["way_field"] => :way, settings["lead_field"] => :lead }.compact
          options = { level: (settings["level_options"] || {}).invert, way: (settings["way_options"] || {}).invert }
          ::CustomValue.where(customized_type: "Project", customized_id: ids, custom_field_id: fields.keys)
                       .pluck(:customized_id, :custom_field_id, :value)
                       .each_with_object(Hash.new { |h, k| h[k] = {} }) do |(project_id, field_id, value), out|
            key = fields[field_id]
            next if value.blank?

            out[project_id][key] = key == :lead ? value.to_i : options[key][value.to_i]&.to_sym
          end
        end

        # { [project_id, user_id] => first role name } for the leads.
        def lead_roles(values)
          pairs = values.filter_map { |project_id, v| [project_id, v[:lead]] if v[:lead] }
          return {} if pairs.empty?

          ::Member.where(project_id: pairs.map(&:first), user_id: pairs.map(&:last)).includes(:roles).each_with_object({}) do |member, out|
            out[[member.project_id, member.user_id]] = member.roles.min_by(&:position)&.name
          end
        end

        # { project_id => { work:, done:, closed_share: } }: work and done hours of the root work packages, and the
        # share of closed work packages for projects without estimates.
        def work_by_project(ids)
          roots = ::WorkPackage.where(project_id: ids, parent_id: nil).where.not(derived_estimated_hours: nil)
          sums = roots.group(:project_id).pluck(:project_id, Arel.sql("SUM(derived_estimated_hours)"),
                                                Arel.sql("SUM(COALESCE(derived_remaining_hours, 0))"))
          # Steering items are no work: a decision taken or a risk closed does not move a project on.
          counts = ::WorkPackage.where(project_id: ids).where.not(type_id: ::Type.where(name: NOT_WORK).select(:id)).joins(:status).group(:project_id)
                                .pluck(:project_id, Arel.sql("COUNT(*)"), Arel.sql("SUM(CASE WHEN statuses.is_closed THEN 1 ELSE 0 END)"))
          out = Hash.new { |h, k| h[k] = {} }
          sums.each { |id, total, remaining| out[id].merge!(work: total.to_f, done: total.to_f - remaining.to_f) }
          counts.each { |id, total, closed| out[id][:closed_share] = total.to_i.positive? ? closed.to_f / total.to_i : nil }
          out
        end

        # { project_id => date }: the end of the last life cycle phase, else the latest version, else the latest work package.
        def finish_by_project(ids)
          wps = ::WorkPackage.where(project_id: ids).group(:project_id).maximum(:due_date)
          versions = ::Version.where(project_id: ids).group(:project_id).maximum(:effective_date)
          phases = defined?(::Project::Phase) ? ::Project::Phase.active.where(project_id: ids).group(:project_id).maximum(:finish_date) : {}
          ids.to_h { |id| [id, phases[id] || versions[id] || wps[id]] }.compact
        end

        # The projects whose initiation request (the creation wizard's work package) is still open.
        def requested_ids(projects)
          pairs = projects.filter_map do |project|
            id = project.try(:project_creation_wizard_artifact_work_package_id)
            [project.id, id] if id
          end
          return [] if pairs.empty?

          open = ::WorkPackage.where(id: pairs.map(&:last)).joins(:status).where(statuses: { is_closed: false }).pluck(:id)
          pairs.select { |_, wp| open.include?(wp) }.map(&:first)
        end

        # Work items group by project with the same label and way of working (change work-items).
        public :attribute_values

        def percent(done, work)
          [[(done.to_f / work.to_f * 100).round, 0].max, 100].min
        end
      end
    end
  end
end
