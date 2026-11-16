# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The sprint board and the Meetings calendar made for a widget, as the ministry twin draws them (16 November 2026,
    # design-system ADR 0039). This works out their columns and blocks; the views draw them. Plain Ruby.
    module WidgetBoards
      ON_HOLD = ["On hold", "Waiting", "Blocked"].freeze
      # The columns a sprint board always has, as on Boards, when the instance has these statuses.
      BASE = ["New", "In development", "In review"].freeze
      # The working day the calendar shows, 9:00 to 17:00.
      FROM = 9
      TO = 17
      KINDS = %i[refinement review retrospective planning other].freeze

      module_function

      # items: [{ status:, closed:, points: }] of the running sprint. order: the instance's statuses in board order;
      # done: the closed status a sprint ends in. Returns [{ status:, items:, points:, count: }]: New, In development
      # and In review even when empty, then any other open status a card is in, then the closed ones, the first of them
      # always. A card on hold is in the In development column (or In progress), marked; a status the instance does
      # not order comes after the ones it does.
      def sprint_columns(items, order:, done: nil)
        order = Array(order)
        hold_into = (["In development", "In progress"] & order).first
        status = ->(item) { ON_HOLD.include?(item[:status]) && hold_into ? hold_into : item[:status].to_s }
        open_names = (BASE & order) + items.reject { |i| i[:closed] }.map(&status)
        closed_names = [done].compact + items.select { |i| i[:closed] }.map(&status)
        rank = ->(name) { order.index(name) || order.length }
        names = open_names.uniq.sort_by { |n| [rank.(n), n] } + (closed_names.uniq - open_names).sort_by { |n| [n == done ? 0 : 1, rank.(n), n] }
        groups = items.group_by(&status)
        names.map do |name|
          list = groups.fetch(name, [])
          { status: name, items: list, points: list.sum { |i| i[:points].to_i }, count: list.length }
        end
      end

      def on_hold?(item) = ON_HOLD.include?(item[:status].to_s)

      # What a meeting is, from its title: :refinement, :review, :retrospective, :planning or :other.
      def meeting_kind(title)
        case title.to_s
        when /retro/i then :retrospective
        when /review/i then :review
        when /planning/i then :planning
        when /refine|grooming|stand-?up|daily/i then :refinement
        else :other
        end
      end

      # The Monday of the week `offset` weeks from the one of `today`.
      def monday(today, offset = 0) = today - ((today.wday + 6) % 7) + (offset * 7)

      # meetings: [{ start: Time, finish: Time or nil, title:, ... }] in the person's zone. Returns the five working
      # days from `monday`, each { date:, today:, now: (where now is today, in % of the day shown, or nil),
      # blocks: [{ meeting:, kind:, top:, height: }] } with top and height in % of 9:00 to 17:00; a meeting before or
      # after those hours is drawn at the edge, at least a quarter of an hour.
      def meeting_week(meetings, monday:, now:)
        span = (TO - FROM).to_f
        at = ->(time) { ((time.hour + (time.min / 60.0)) - FROM).clamp(0, span) / span * 100 }
        (0..4).map do |i|
          date = monday + i
          blocks = meetings.select { |m| m[:start].to_date == date }.sort_by { |m| m[:start] }.map do |m|
            top = at.(m[:start])
            top = [top, 100 - (25 / span)].min
            finish = m[:finish] && m[:finish] > m[:start] ? m[:finish] : m[:start] + 3600
            height = [at.(finish) - top, 25 / span].max
            { meeting: m, kind: meeting_kind(m[:title]), top: top.round(2), height: height.round(2) }
          end
          today = date == now.to_date
          hour = now.hour + (now.min / 60.0)
          { date:, today:, now: (((hour - FROM) / span * 100).round(2) if today && hour >= FROM && hour <= TO), blocks: }
        end
      end
    end
  end
end
