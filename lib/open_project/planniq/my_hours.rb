# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # My hours as a calendar (OpResources): a person's logged hours per day, their allocations spread over the working
    # days as planned hours, the planned hours they moved, and their time off. The rules are plain Ruby; `calendar`
    # reads OpenProject and needs Rails.
    module MyHours
      COLOURS = %w[#3669a5 #a48ad0 #d9a12b #1d8a99 #3f9a6b #d13438 #8a8f98 #e0b35a].freeze
      BEFORE = 70 # days of logged hours shown before today
      AFTER = 120 # days of planned hours shown from today

      module_function

      def working_day?(day) = !day.saturday? && !day.sunday?

      # { day => hours } of planned hours: each allocation's hours a week spread evenly over the working days it covers,
      # none on a day off. allocations: [{ project_id:, hours:, from:, to: }]; off: a set of dates.
      def spread(allocations, from:, to:, off: [])
        out = Hash.new { |h, k| h[k] = Hash.new(0.0) }
        allocations.each do |a|
          first = [a[:from] || from, from].max
          last = [a[:to] || to, to].min
          (first..last).each do |day|
            next if !working_day?(day) || off.include?(day)

            out[day][a[:project_id]] += a[:hours].to_f / 5
          end
        end
        out
      end

      # The plan with the moved hours: [{ project_id:, from:, to:, hours: }] taken off one day and put on another; a day
      # never goes below zero.
      def apply(plan, shifts)
        shifts.each do |s|
          have = plan[s[:from]][s[:project_id]]
          moved = [s[:hours].to_f, have].min
          next unless moved.positive?

          plan[s[:from]][s[:project_id]] = (have - moved).round(2)
          plan[s[:to]][s[:project_id]] += moved
        end
        plan
      end

      def short(name)
        words = name.to_s.split(/\s+/).reject { |w| w.match?(/\A(of|the|and|for)\z/i) }
        (words.length > 1 ? words.first(2).map { |w| w[0] } : [name.to_s[0, 2]]).join.upcase
      end

      # Everything the calendar draws, for a person: { today:, items: [...], off: { "yyyy-mm-dd" => note }, projects: {} }.
      def calendar(user, today: Date.today)
        from = today - BEFORE
        to = today + AFTER
        off = {}
        ::Planniq::TimeOff.where(user:).where(to_date: from.., from_date: ..to).find_each do |t|
          (t.from_date..t.to_date).each { |d| off[d] = t.note.presence || "Time off" }
        end
        entries = ::TimeEntry.where(user:, spent_on: from..to).includes(:project, :entity).order(:spent_on, :id).to_a
        allocations = ::Planniq::Allocation.where(principal_id: user.id).where("to_date IS NULL OR to_date >= ?", today).to_a
        plan = spread(allocations.map { |a| { project_id: a.project_id, hours: a.hours, from: a.from_date, to: a.to_date } }, from: today, to:, off: off.keys)
        shifts = ::Planniq::PlanShift.where(user:).where(from_date: today.., to_date: today..).order(:id)
                                     .map { |s| { project_id: s.project_id, from: s.from_date, to: s.to_date, hours: s.hours } }
        apply(plan, shifts)
        ids = (entries.map(&:project_id) + allocations.map(&:project_id)).uniq
        projects = ::Project.where(id: ids).order(:name).to_a.each_with_index.to_h do |p, i|
          [p.id, { name: p.name, short: short(p.name), color: COLOURS[i % COLOURS.length] }]
        end
        items = entries.map do |e|
          wp = e.entity.is_a?(::WorkPackage) ? e.entity : nil
          { id: "t#{e.id}", day: e.spent_on.iso8601, project: e.project_id, wp: wp && ItemKeys.of(wp), what: e.comments.presence || wp&.subject || "",
            h: e.hours.to_f.round(2), kind: "logged" }
        end
        plan.keys.sort.each do |day|
          plan[day].each do |project_id, hours|
            next unless hours.round(2).positive?

            items << { id: "p#{project_id}-#{day.iso8601}", day: day.iso8601, project: project_id, h: hours.round(2), kind: "planned" }
          end
        end
        { today: today.iso8601, items:, off: off.transform_keys(&:iso8601), projects: projects.transform_keys(&:to_s) }
      end

      # Moves hours to another day: a time entry of the person's own changes its date; planned hours become a shift.
      # Returns true, or an error key.
      def move!(user, id:, to:, today: Date.today)
        day = Date.parse(to.to_s)
        case id.to_s
        when /\At(\d+)\z/
          entry = ::TimeEntry.find_by(id: Regexp.last_match(1), user:)
          return :not_found unless entry

          entry.update_columns(spent_on: day, tyear: day.year, tmonth: day.month, tweek: day.cweek) ? true : :invalid
        when /\Ap(\d+)-(\d{4}-\d{2}-\d{2})\z/
          project_id = Regexp.last_match(1).to_i
          from = Date.parse(Regexp.last_match(2))
          return :past if from < today || day < today

          hours = calendar(user, today:)[:items].find { |i| i[:id] == id.to_s }&.dig(:h)
          return :not_found unless hours

          ::Planniq::PlanShift.create!(user:, project_id:, from_date: from, to_date: day, hours:)
          true
        else
          :not_found
        end
      rescue Date::Error
        :invalid
      end
    end
  end
end
