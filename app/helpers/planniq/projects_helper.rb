# frozen_string_literal: true

module Planniq
  # The cells of the Projects list (change projects-list): the label and the status as pills, the way of working, the
  # lead with OpenProject's avatar (thematiq turns it into the twin's portrait) and the progress as a bar. Only markup
  # and class names: the look is thematiq's (ADR 0015, stylesheets/components/20-planniq-pages.css).
  module ProjectsHelper
    KIND_GROUP = { solution_train: "solution", release_train: "trains", scrum_team: "teams", kanban_team: "teams",
                   portfolio: "portfolio-level", program: "program" }.freeze

    def planniq_kind_cell(row)
      tag.span(row[:label], class: ["planniq-kind", ("planniq-kind--#{KIND_GROUP[row[:kind]]}" if KIND_GROUP[row[:kind]])])
    end

    def planniq_way_cell(row)
      return "–" if row[:way].blank?

      tag.span(row[:way], class: OpenProject::Planniq::WaysOfWorking.css_classes(row[:way]))
    end

    # A team or train has no end: "Long-lived" in quiet italics, as OpProjects writes it.
    def planniq_finish_cell(row)
      return row[:finish_text] unless row[:finish_sort] == "9999-12-31"

      tag.span(row[:finish_text], class: "planniq-finish--long")
    end

    def planniq_lead_cell(row, leads)
      user = leads[row[:lead_id]]
      return "–" if user.nil?

      tag.span(class: "planniq-lead") do
        safe_join([
                    avatar(user, size: "default", hide_name: true, hover_card: { active: false }),
                    tag.span(class: "planniq-lead__text") do
                      safe_join([tag.span(user.name, class: "planniq-lead__name"),
                                 (tag.span(row[:lead_role], class: "planniq-lead__role") if row[:lead_role].present?)].compact)
                    end
                  ])
      end
    end

    def planniq_status_cell(row)
      return "–" if row[:status_key].nil?

      tag.span(row[:status], class: "planniq-status planniq-status--#{row[:status_key].to_s.tr('_', '-')}")
    end

    def planniq_progress_cell(row)
      return row[:progress_text] if row[:progress].nil?

      tag.span(class: "planniq-progress planniq-progress--#{row[:status_key].to_s.tr('_', '-')}") do
        safe_join([
                    tag.span(tag.span(class: "planniq-progress__done", style: "width: #{row[:progress].to_i}%"),
                             class: "planniq-progress__bar", role: "img", "aria-label": row[:progress_text]),
                    tag.span(row[:progress_text], class: "planniq-progress__text")
                  ])
      end
    end

    # The rows for thematiq's ListTable: { id:, href:, level:, group:, name:, line:, cells:, sort:, filters: }.
    def planniq_table_rows(rows, leads)
      rows.map do |row|
        { id: row[:id], href: project_path(row[:identifier]), level: row[:level], group: row[:group], name: row[:name],
          # The line under the name says what the row is about; its people sit in Team members (10 November 2026).
          line: planniq_note_without_way(row[:brief] || row[:note]).split(" · ").grep_v(/\Avalue stream /i).join(" · "),
          # The project's tile before its name (10 November 2026): the project icons turn it into the icon of its kind
          # and method, on Projects and Portfolios alike.
          icon: tag.span(row[:name].to_s.split.map { |w| w[0] }.join.first(2).upcase, class: "planniq-home__initials planniq-portfolio__tile", "aria-hidden": "true"),
          cells: { label: planniq_kind_cell(row), way: planniq_way_cell(row), lead: planniq_lead_cell(row, leads),
                   members: row[:members].to_i.positive? ? t("planniq.projects.members", count: row[:members].to_i) : "–",
                   status: planniq_status_cell(row), progress: planniq_progress_cell(row), finish: planniq_finish_cell(row) },
          sort: { label: row[:label].to_s, way: row[:way].to_s, lead: row[:lead_name].to_s, members: row[:members].to_i, status: row[:status],
                  progress: row[:progress] || -1, finish: row[:finish_sort] || "" },
          filters: row[:facets] }
      end
    end

    # The group rows for thematiq's ListTable.
    def planniq_table_groups(groups)
      groups.transform_values do |group|
        # A portfolio phase names its portfolio after it (note), a portfolio without phases says so (12 November 2026).
        owner = [group[:owner] && t("planniq.projects.owner", name: group[:owner]), group[:note]].compact.join(" · ").presence
        { id: group[:id], kind: group[:kind], label: group[:label], owner:, href: group[:identifier] && project_path(group[:identifier]) }
      end
    end

    def planniq_columns
      [{ key: :name, label: t("planniq.projects.columns.name") }, { key: :label, label: t("planniq.projects.columns.label") },
       { key: :way, label: t("planniq.projects.columns.way") }, { key: :lead, label: t("planniq.projects.columns.lead") },
       { key: :members, label: t("planniq.projects.columns.members") }, { key: :status, label: t("planniq.projects.columns.status") }, { key: :progress, label: t("planniq.projects.columns.progress") },
       { key: :finish, label: t("planniq.projects.columns.finish") }]
    end
  end
end
