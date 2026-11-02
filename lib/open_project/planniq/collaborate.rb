# frozen_string_literal: true

require "date"
require "time"

module OpenProject
  module Planniq
    # Meetings, wiki and news across projects (change meetings-wiki-news, ADR 0034; OpAllMeetings, OpAllWiki, OpNews):
    # the month calendar, when a meeting can be joined, and the minutes a meeting shares to its project's wiki with its
    # actions as work items. Plain Ruby, tested without Rails; CollaboratePages loads and writes.
    module Collaborate
      # A meeting can be joined from this many minutes before it starts until it ends.
      JOIN_BEFORE = 10
      NOTES_PARENT = "Meeting notes"
      ACTION = /\A\s*action\s*[:\-–]\s*/i

      # The filter pills of OpNews: a news item belongs to the group of its project's kind. A portfolio's news is for
      # everyone in it.
      NEWS_GROUPS = {
        projects: %i[project subproject program], trains: %i[solution_train release_train],
        teams: %i[scrum_team kanban_team], everyone: %i[portfolio]
      }.freeze

      class << self
        # :projects, :trains, :teams, :everyone, or nil for a project without a kind.
        def news_group(kind)
          NEWS_GROUPS.find { |_, kinds| kinds.include?(kind&.to_sym) }&.first
        end

        # "Today, 07:40" for today, else the weekday and date ("Sun 11 Oct"), with the year when it is not this year.
        def news_when(time, today: Date.today)
          return "Today, #{time.strftime('%H:%M')}" if time.to_date == today

          time.strftime(time.year == today.year ? "%a %-d %b" : "%a %-d %b %Y")
        end

        # The weeks of a month, Monday first: [[date, ...7], ...], days outside the month included.
        def month(day)
          first = Date.new(day.year, day.month, 1)
          start = first - (first.cwday - 1)
          last = first.next_month - 1
          finish = last + (7 - last.cwday)
          (start..finish).each_slice(7).to_a
        end

        def join?(start, minutes, now: Time.now)
          return false if start.nil?

          from = start - (JOIN_BEFORE * 60)
          to = start + (minutes.to_f * 60)
          now >= from && now <= to
        end

        def minutes_title(title, date) = "Minutes #{title}, #{date.day} #{Date::MONTHNAMES[date.month]} #{date.year}"

        def action?(note) = note.to_s.match?(ACTION)

        # The first line of an action, at most twelve words, as the subject of its work item.
        def action_subject(note)
          words = note.to_s.sub(ACTION, "").lines.first.to_s.split
          words.length > 12 ? "#{words.first(12).join(' ')}…" : words.join(" ")
        end

        # The minutes as Markdown: { title:, date:, participants: [names], items: [{ title:, notes:, outcomes: [{ kind:,
        # notes:, work_package_id: }] }] }.
        def minutes_text(meeting)
          out = ["**#{meeting[:date]}** · #{meeting[:participants].join(', ')}", ""]
          meeting[:items].each do |item|
            out << "## #{item[:title]}"
            out << item[:notes].to_s.strip if item[:notes].to_s.strip != ""
            item[:outcomes].each do |o|
              label = { "decision" => "Decision", "work_package" => "Action" }[o[:kind].to_s] || "Note"
              text = o[:work_package_id] ? "#{o[:notes].to_s.sub(ACTION, '').strip} (###{o[:work_package_id]})" : o[:notes].to_s.strip
              out << "- **#{label}:** #{text}"
            end
            out << ""
          end
          out.join("\n").strip + "\n"
        end
      end
    end
  end
end
