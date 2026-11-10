# frozen_string_literal: true

module Planniq
  # The cells of the portfolio backlog (change portfolios): the ways of working as chips and the budget as a bar of
  # spent against budget. Only markup and class names; the look is thematiq's.
  module PortfoliosHelper
    def planniq_ways_cell(ways)
      return "–" if ways.blank?

      safe_join(ways.map { |way| tag.span(way, class: OpenProject::Planniq::WaysOfWorking.css_classes(way)) }, " ")
    end

    def planniq_money_cell(money)
      return tag.span("–", class: "planniq-list__meta") if money.nil?

      return tag.span(t("planniq.portfolios.spent", spent: planniq_amount(money[:spent])), class: "planniq-money__text") unless money[:budget].to_f.positive?

      text = t("planniq.portfolios.spent_of", spent: planniq_amount(money[:spent]), budget: planniq_amount(money[:budget]))
      tag.span(class: ["planniq-money", ("planniq-money--over" if money[:share] > 100)]) do
        safe_join([tag.span(tag.span(class: "planniq-money__spent", style: "width: #{[money[:share], 100].min}%"),
                            class: "planniq-money__bar", role: "img", "aria-label": text),
                   tag.span(text, class: "planniq-money__text")])
      end
    end

    def planniq_amount(value)
      value = value.to_f
      return "€ #{(value / 1_000_000).round(1)}m" if value >= 1_000_000
      return "€ #{format('%g', (value / 1000).round(1))}k" if value >= 1000

      "€ #{value.round}"
    end

    # Each row gets its project's tile, which the project icons turn into the icon of its kind and method, and its
    # note loses the way of working: the Label and Way of working columns say it already (10 November 2026).
    def planniq_backlog_rows(rows, leads)
      planniq_table_rows(rows, leads).each_with_index.map do |table_row, i|
        row = rows[i]
        table_row.merge(line: planniq_note_without_label(planniq_note_without_way(row[:note])),
                        cells: table_row[:cells].merge(way: planniq_ways_cell(row[:ways]), budget: planniq_money_cell(row[:money]),
                                                       goals: row[:goals].to_i.zero? ? "–" : row[:goals].to_s))
      end
    end

    WAY_WORDS = /\A(agile|classic|hybrid|waterfall|prince ?2|pm²|pm2|pm²-agile|pm2-agile|agifall|scrum|kanban|safe|lean)\z/i

    def planniq_note_without_way(note)
      note.to_s.split(" · ").reject { |part| part.strip.match?(WAY_WORDS) }.join(" · ")
    end

    # Nor the label (10 November 2026): what a row is and its value stream, a label too, stand in the Label column.
    LABEL_WORDS = /\A(portfolio|program|project|subproject|solution train|release train|agile release train|art|scrum team|kanban team|simple project)\z/i

    def planniq_note_without_label(note)
      note.to_s.split(" · ").reject { |part| part.strip.match?(LABEL_WORDS) || part.strip.match?(/\Avalue stream /i) }.join(" · ")
    end

    # A portfolio's row (9 November 2026): #1 and its name, its owner under Owner, no count of its items.
    def planniq_portfolio_groups(groups)
      users = ::User.where(id: groups.values.filter_map { |g| g[:owner_id] }).index_by(&:id)
      planniq_table_groups(groups).to_h do |name, info|
        owner = { lead_id: groups[name][:owner_id], lead_role: t("planniq.streams.portfolio_owner") }
        [name, info.merge(kind: nil, owner: nil, count: false, cells: { lead: planniq_lead_cell(owner, users) })]
      end
    end

    def planniq_backlog_columns
      # A Label column, and ways of working before the owner (9 November 2026), as OpPortfolios.
      [{ key: :name, label: t("planniq.projects.columns.name") }, { key: :label, label: t("planniq.projects.columns.label") },
       { key: :way, label: t("planniq.projects.columns.way") },
       { key: :lead, label: t("planniq.portfolios.owner") }, { key: :budget, label: t("planniq.portfolios.budget") },
       { key: :status, label: t("planniq.projects.columns.status") }, { key: :goals, label: t("planniq.portfolios.goals") }]
    end
  end
end
