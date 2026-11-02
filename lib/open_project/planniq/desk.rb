# frozen_string_literal: true

module OpenProject
  module Planniq
    # The service desk (change service-desk, ADR 0033; OpServiceDesk): the kinds of request with their service level,
    # SLA time left in working hours, and whether a request is on time, at risk or breached; the queues a request
    # falls in. Plain Ruby, tested without Rails; DeskPage loads.
    module Desk
      # Kind => the type of its work items, the service level in working hours per priority, and the portal form.
      KINDS = {
        "incident" => { type: "Incident", sla: { "High" => 4, "Normal" => 16, "Low" => 40 } },
        "access" => { type: "Access", sla: { "High" => 2, "Normal" => 8, "Low" => 8 } },
        "service" => { type: "Service request", sla: { "High" => 8, "Normal" => 24, "Low" => 40 } },
        "change" => { type: "Change", sla: { "High" => 8, "Normal" => 40, "Low" => 40 } },
        "idea" => { type: "Idea", sla: { "High" => 40, "Normal" => 80, "Low" => 120 } },
        "question" => { type: "Question", sla: { "High" => 4, "Normal" => 8, "Low" => 16 } }
      }.freeze
      QUEUES = %w[open mine unassigned at_risk breached approval ideas].freeze
      CHANNELS = %w[portal mail phone].freeze
      DAY_START = 8
      DAY_END = 17

      class << self
        def kind_of(type_name) = KINDS.find { |_, k| k[:type] == type_name }&.first

        # The service level of a request in working hours: by its kind and priority, Normal when the priority is not
        # one of the three.
        def sla_hours(kind, priority)
          levels = KINDS.fetch(kind.to_s, KINDS["service"])[:sla]
          levels[priority.to_s] || levels["Normal"]
        end

        # The moment a number of working hours after a start: Monday to Friday, 8 to 17.
        def add_working_hours(start, hours)
          time = into_working_time(start)
          left = hours.to_f * 3600
          while left.positive?
            end_of_day = at(time, DAY_END)
            room = end_of_day - time
            return time + left if left <= room

            left -= room
            time = into_working_time(at(time, DAY_START) + 86_400)
          end
          time
        end

        # The moment a number of working hours before an end (the demo sets "breached 2 h ago" this way).
        def subtract_working_hours(finish, hours)
          time = finish.utc
          left = hours.to_f * 3600
          loop do
            if !working_day?(time) || time <= at(time, DAY_START)
              time = at(time, DAY_END) - 86_400
              next
            end
            time = at(time, DAY_END) if time > at(time, DAY_END)
            room = time - at(time, DAY_START)
            return time - left if left <= room

            left -= room
            time = at(time, DAY_END) - 86_400
          end
        end

        # A due moment from working hours left now: positive ahead, negative behind.
        def due_from_left(now, left) = left.negative? ? subtract_working_hours(now, -left) : add_working_hours(now, left)

        # Working hours from now to a due moment; negative once it has passed (working hours since).
        def time_left(now, due)
          return -working_between(due, now) if due < now

          working_between(now, due)
        end

        def working_between(from, to)
          seconds = 0.0
          time = from
          while time < to
            if working_day?(time)
              day_from = [time, at(time, DAY_START)].max
              day_to = [to, at(time, DAY_END)].min
              seconds += day_to - day_from if day_to > day_from
            end
            time = at(time, 0) + 86_400
          end
          (seconds / 3600).round(2)
        end

        # On time, at risk (a quarter of the service level or one hour left, whichever is more) or breached.
        def sla_state(left, total)
          return :breached if left <= 0
          return :at_risk if left <= [1.0, total.to_f / 4].max

          :on_time
        end

        # "3 h left", "30 min left", "2 h ago".
        def left_words(left)
          amount = left.abs
          text = amount < 1 ? "#{(amount * 60).round} min" : "#{amount.round} h"
          left.negative? ? [:ago, text] : [:left, text]
        end

        # The queues a request is in: { open:, mine:, ... } of a request { state:, assignee_id:, kind:, approval: }.
        def queues(request, user_id)
          q = %w[open]
          q << "mine" if request[:assignee_id] && request[:assignee_id] == user_id
          q << "unassigned" if request[:assignee_id].nil?
          q << "at_risk" if request[:state] == :at_risk
          q << "breached" if request[:state] == :breached
          q << "approval" if request[:approval]
          q << "ideas" if request[:kind] == "idea"
          q
        end

        private

        def at(time, hour) = Time.utc(time.year, time.month, time.day, hour)

        def working_day?(time) = !time.saturday? && !time.sunday?

        # The first working moment at or after a time.
        def into_working_time(time)
          time = time.utc
          loop do
            if !working_day?(time) || time >= at(time, DAY_END)
              time = at(time, DAY_START) + 86_400
            elsif time < at(time, DAY_START)
              time = at(time, DAY_START)
            else
              return time
            end
          end
        end
      end
    end
  end
end
