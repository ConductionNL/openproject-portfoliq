# frozen_string_literal: true

module OpenProject
  module Planniq
    # A portfolio's Roadmap the SAFe way, as OpPortfolioRoadmaps draws it (9 November 2026, ADR 0039): five program
    # increments as columns (the one before now, now and three ahead), the portfolio roadmap with its epics and
    # capabilities and the milestones of the projects that are not on a train, then a roadmap per release train with
    # its features and milestones. A bar spans the increments of its dates; an epic without dates spans those of the
    # work under it. Closed work is done, work that starts by the end of the current increment is committed, the rest
    # a forecast. Increments the trains have not planned yet follow the cadence of the last two. Needs Rails.
    module PiRoadmap
      COLUMNS = 5
      PORTFOLIO_TYPES = %w[Epic Capability].freeze
      # Every other project (10 November 2026): its larger work, or a team's stories when it has none.
      PROJECT_TYPES = ["Goal", "Key result", "Epic", "Capability", "Request", "Feature", "Enabler", "Deliverable"].freeze
      TEAM_TYPES = ["User story", "Task", "Bug"].freeze

      class << self
        def for(project, user, today: Date.today)
          return for_project(project, user, today:) unless PiPages.portfolio?(project)

          arts = PiPages.send(:children_of_kind, project, %i[release_train], deep: true)
          pis = increments(arts, today)
          return nil if pis.empty?

          scope = [project.id] + project.descendants.where(active: true).pluck(:id)
          art_scopes = arts.to_h { |art| [art, [art.id] + art.descendants.where(active: true).pluck(:id)] }
          outside = scope - art_scopes.values.flatten
          current = pis.index { |pi| today.between?(pi[:start], pi[:finish]) } || 0
          sections = [section(:portfolio, project.name, items(user, outside, PORTFOLIO_TYPES), milestones(user, outside), pis, current)]
          art_scopes.each { |art, ids| sections << section(:art, art.name, items(user, ids, %w[Feature]), milestones(user, ids), pis, current, art:) }
          { pis:, current:, today: fraction(today, pis), sections: }
        end

        # Any project's Roadmap as the portfolio's (10 November 2026, ADR 0039): the increments of the trains, a section
        # for the project's own work and one for each project right under it (with the projects under that), each with
        # its milestones and its larger work as bars; a team shows its stories when it has nothing larger.
        def for_project(project, user, today: Date.today)
          pis = increments(nil, today)
          return nil if pis.empty?

          current = pis.index { |pi| today.between?(pi[:start], pi[:finish]) } || 0
          sections = [project_section(project, user, [project.id], pis, current, own: true)]
          project.children.where(active: true).order(:lft).each do |child|
            ids = [child.id] + child.descendants.where(active: true).pluck(:id)
            sections << project_section(child, user, ids, pis, current, own: false)
          end
          sections.reject! { |s| !s[:own] && s[:bars].empty? && s[:marks].empty? }
          { pis:, current:, today: fraction(today, pis), sections: }
        end

        # [{ name:, start:, finish: }]: the increments around today, from the trains' own and on their cadence.
        def increments(arts, today)
          known = (arts ? ::Planniq::ProgramIncrement.where(project: arts) : ::Planniq::ProgramIncrement.all).order(:start_date).to_a
                    .uniq(&:name).map { |pi| { name: pi.name, start: pi.start_date, finish: pi.end_date } }
          return [] if known.empty?

          step = known.length > 1 ? (known[-1][:start] - known[-2][:start]).to_i : 91
          list = known.dup
          list.unshift(shift(list.first, -step)) while list.first[:start] > today - step
          (COLUMNS + 2).times { list << shift(list.last, step) }
          at = list.index { |pi| today.between?(pi[:start], pi[:finish]) } || list.index { |pi| pi[:start] > today } || 0
          list[[at - 1, 0].max, COLUMNS]
        end

        private

        def shift(pi, days)
          year, number = pi[:name].to_s.scan(/\d+/).map(&:to_i)
          number = number.to_i + (days.positive? ? 1 : -1)
          if number > 4 then year += 1; number = 1 elsif number < 1 then year -= 1; number = 4 end
          { name: "PI #{year}.#{number}", start: pi[:start] + days, finish: pi[:finish] + days }
        end

        def items(user, ids, types)
          ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { name: types })
                       .includes(:type, :status, :project).order(:id).to_a
        end

        def milestones(user, ids)
          ::WorkPackage.visible(user).where(project_id: ids).joins(:type).where(types: { name: "Milestone" })
                       .where.not(due_date: nil).includes(:project).order(:due_date).to_a
        end

        def project_section(project, user, ids, pis, current, own:)
          list = items(user, ids, PROJECT_TYPES)
          list = items(user, ids, TEAM_TYPES).first(20) if list.empty?
          kind = Attributes.kind_of(project)
          section(:project, project.name, list, milestones(user, ids), pis, current, art: project)
            .merge(own:, label: ProjectRows.label(kind) || project.workspace_type.to_s.humanize, lead: lead_of(project))
        end

        def lead_of(project)
          role = ::Role.where(name: ["Project admin", "Project manager", "Product owner", "Release train engineer"]).pluck(:id)
          ::Member.joins(:member_roles).where(project:, member_roles: { role_id: role }).includes(:principal).first&.principal&.name
        rescue StandardError
          nil
        end

        def section(level, name, list, marks, pis, current, art: nil)
          bars = list.map { |wp| bar(wp, pis, current) }.sort_by { |b| [b[:from] || 99, b[:wp].id] }
          { level:, name:, art:, bars:, count: bars.length,
            marks: marks.filter_map { |m| (i = column(m.due_date, pis)) && { wp: m, column: i } } }
        end

        def bar(wp, pis, current)
          from, to = dates(wp)
          a = from && column(from, pis, clamp: true)
          b = to && column(to, pis, clamp: true)
          a ||= b
          b ||= a
          kind = if wp.status&.is_closed then :done
                 elsif a && a <= current then :committed
                 else :forecast
                 end
          { wp:, from: a, to: b, kind: }
        end

        # A work item's own dates, else those of the work under it.
        def dates(wp)
          return [wp.start_date || wp.due_date, wp.due_date || wp.start_date] if wp.start_date || wp.due_date

          under = wp.descendants
          [under.minimum(:start_date) || under.minimum(:due_date), under.maximum(:due_date) || under.maximum(:start_date)]
        end

        def column(date, pis, clamp: false)
          i = pis.index { |pi| date.between?(pi[:start], pi[:finish] + 2) }
          return i if i
          return nil unless clamp
          return 0 if date < pis.first[:start]
          return pis.length - 1 if date > pis.last[:finish]

          pis.index { |pi| pi[:start] > date }
        end

        def fraction(day, pis)
          i = pis.index { |pi| day.between?(pi[:start], pi[:finish]) }
          return nil unless i

          pi = pis[i]
          ((i + (day - pi[:start]).to_f / [(pi[:finish] - pi[:start]).to_i, 1].max) / pis.length * 100).round(2)
        end
      end
    end
  end
end
