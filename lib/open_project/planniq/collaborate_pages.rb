# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Meetings, wiki and news across projects (change meetings-wiki-news): callbacks on OpenProject's global Meetings
    # and News lists render planniq's pages, a global Wiki page reads every visible wiki, and Share minutes writes a
    # meeting's minutes to its project's wiki with its actions as work items. ?classic=1 keeps OpenProject's own lists.
    # The rules are in Collaborate. Needs Rails.
    module CollaboratePages
      PAST = 12
      UPCOMING = 10

      class << self
        def install!
          install(::MeetingsController, MeetingsCallbacks) if defined?(::MeetingsController)
          install(::NewsController, NewsCallbacks)
        end

        # within: a project, for its own Meetings: its meetings and those of the projects under it (9 November 2026).
        def meetings(user, month: Date.today, now: Time.current, within: nil)
          scope = ::Meeting.visible(user).not_templated.includes(:project)
          scope = scope.where(project_id: within.self_and_descendants.select(:id)) if within
          weeks = Collaborate.month(month)
          in_month = scope.where(start_time: weeks.first.first.beginning_of_day..weeks.last.last.end_of_day).order(:start_time).to_a
          upcoming = scope.where(start_time: (now - 3.hours)..).order(:start_time).limit(UPCOMING).to_a
                          .select { |m| m.start_time + (m.duration.to_f * 3600) >= now }
          past = scope.where(start_time: ...now).order(start_time: :desc).limit(PAST).to_a
          minutes = minutes_pages(past)
          projects = (in_month + upcoming + past).map(&:project).uniq
          { month: Date.new(month.year, month.month, 1), weeks:, in_month:, upcoming:, past:, minutes:, now:,
            colours: projects.each_with_index.to_h { |p, i| [p&.id, (i % 8) + 1] } }
        end

        # A card per project with a wiki, its recently edited pages and the pages the person watches.
        def wikis(user)
          projects = ::Project.visible(user).active.select { |p| p.module_enabled?(:wiki) && p.wiki }
          # The object guide is in every wiki: it says nothing about what a project wrote, so it stays out of these lists.
          pages = ::WikiPage.where(wiki_id: projects.map { |p| p.wiki.id }).where.not("title LIKE ?", "OpenProject object guide%")
                            .order(updated_at: :desc).to_a.group_by(&:wiki_id)
          watched = ::Watcher.where(user:, watchable_type: "WikiPage").pluck(:watchable_id)
          cards = projects.map { |p| { project: p, pages: pages[p.wiki.id] || [] } }.reject { |c| c[:pages].empty? }
                          .sort_by { |c| -c[:pages].first.updated_at.to_i }
          { cards:, recent: pages.values.flatten.sort_by { |pg| -pg.updated_at.to_i }.first(8),
            watched: ::WikiPage.where(id: watched).includes(wiki: :project).to_a }
        end

        # OpNews: every news item the person may see, newest first, with its project's kind and group, its first image
        # and its comments; the counts per group for the pills and per project for the side card.
        def news(user, project_ids: [], group: nil)
          all = ::News.latest_for(user, count: 0).includes(:project, :author, :attachments).to_a
          kinds = all.map(&:project).uniq.compact.to_h { |p| [p.id, Attributes.kind_of(p)] }
          rows = all.map do |n|
            kind = kinds[n.project_id]
            { news: n, kind:, group: Collaborate.news_group(kind) || :projects,
              image: n.attachments.find { |a| a.content_type.to_s.start_with?("image/") } }
          end
          groups = Collaborate::NEWS_GROUPS.keys.to_h { |g| [g, rows.count { |r| r[:group] == g }] }
          per_project = rows.group_by { |r| r[:news].project }.map { |p, rs| { project: p, count: rs.length, group: rs.first[:group] } }
          shown = rows.select { |r| (project_ids.empty? || project_ids.include?(r[:news].project_id)) && (group.nil? || r[:group] == group) }
          { items: shown.first(50), total: rows.length, groups:, per_project:, chosen: project_ids, group:,
            writable: ::Project.allowed_to(user, :manage_news).active.order(:name).first }
        end

        # Writes a meeting's minutes as a wiki page under Meeting notes, and makes a work item of each action that has
        # none yet. Returns { page:, made: [work packages] }.
        def share_minutes!(meeting, user)
          project = meeting.project
          project.enabled_module_names = project.enabled_module_names | %w[wiki work_package_tracking]
          wiki = project.wiki || ::Wiki.create!(project:, start_page: "Wiki")
          made = []
          types = ::Type.where(id: project.project_types.select(:type_id))
          type = types.find_by(name: "Task") || types.order(:position).first || ::Type.order(:position).first
          items = ::MeetingAgendaItem.where(meeting:).includes(:outcomes, :presenter).order(:position).to_a
          items.each do |item|
            item.outcomes.each do |outcome|
              next unless outcome.kind.to_s == "information" && Collaborate.action?(outcome.notes)

              result = ::WorkPackages::CreateService.new(user:).call(project:, type:, subject: Collaborate.action_subject(outcome.notes),
                                                                    assigned_to: item.presenter, description: outcome.notes)
              next unless result.success?

              outcome.update_columns(kind: ::MeetingOutcome.kinds["work_package"], work_package_id: result.result.id)
              made << result.result
            end
          end
          items.each(&:reload)
          text = Collaborate.minutes_text(
            date: I18n.l(meeting.start_time.to_date, format: :long),
            participants: meeting.participants.select(&:attended?).filter_map { |pa| pa.user&.name || pa.name }.presence ||
                          meeting.participants.filter_map { |pa| pa.user&.name || pa.name },
            items: items.map do |i|
              { title: i.title.presence || i.work_package&.subject.to_s, notes: i.notes,
                outcomes: i.outcomes.map { |o| { kind: o.kind, notes: o.notes, work_package_id: o.work_package_id } } }
            end
          )
          parent = wiki.pages.find_by(title: Collaborate::NOTES_PARENT) || ::WikiPage.create!(wiki:, title: Collaborate::NOTES_PARENT, text: "", author: user)
          title = Collaborate.minutes_title(meeting.title, meeting.start_time.to_date)
          page = wiki.pages.find_by(title:) || ::WikiPage.new(wiki:, title:, parent:, author: user)
          page.text = text
          page.save!
          { page:, made: }
        end

        private

        def install(controller, callbacks)
          return if controller.include?(callbacks)

          controller.include(callbacks)
          controller.helper(::Planniq::ProjectsHelper)
          controller.helper(::Planniq::AgileHelper)
        end

        # { meeting_id => wiki page } of the meetings whose minutes are shared.
        def minutes_pages(meetings)
          titles = meetings.to_h { |m| [Collaborate.minutes_title(m.title, m.start_time.to_date), m.id] }
          ::WikiPage.where(title: titles.keys).to_a.each_with_object({}) { |pg, out| out[titles[pg.title]] = pg }
        end
      end

      # The global Meetings page, and a project's Meetings as the same page for its own meetings and those of the
      # projects under it (9 November 2026, ADR 0039). ?classic=1 keeps OpenProject's list.
      module MeetingsCallbacks
        def self.included(base)
          base.before_action :planniq_meetings, only: :index
        end

        private

        def planniq_meetings
          return if params[:classic].present? || !request.format.html? || !User.current.logged?

          month = params[:month].present? ? (Date.parse("#{params[:month]}-01") rescue Date.today) : Date.today
          @planniq_meetings_within = @project
          @planniq_meetings = CollaboratePages.meetings(User.current, month:, within: @project)
          render "planniq/meetings/index", layout: "base"
        end
      end

      # The global News page; a project's news stay OpenProject's.
      module NewsCallbacks
        def self.included(base)
          base.before_action :planniq_news, only: :index
        end

        private

        def planniq_news
          return if @project || params[:classic].present? || !request.format.html?

          group = Collaborate::NEWS_GROUPS.key?(params[:group].to_s.to_sym) ? params[:group].to_s.to_sym : nil
          @planniq_news = CollaboratePages.news(User.current, project_ids: Array(params[:project]).map(&:to_i).reject(&:zero?), group:)
          render "planniq/news/index", layout: "base"
        end
      end
    end
  end
end
