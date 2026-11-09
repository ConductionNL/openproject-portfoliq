# frozen_string_literal: true

module OpenProject
  module Planniq
    # Dependencies of a project, a team or a train (9 November 2026, ADR 0039), as on the twin's Dependencies card:
    # what its work items need from others and what others need from it. A dependency is OpenProject's own relation:
    # "follows" (the later one waits) or "blocks" (the blocked one waits). Its state follows the dates, with the slack
    # from the providing sprint's real end (Pi.slack): Late, Tight, Planned, or Delivered once the provider is closed.
    # Whether the delivering side agreed is kept in the plugin settings (dependency_agreements): Agreed unless a request waits.
    module Dependencies
      TYPES = %w[follows blocks].freeze
      KEY = "dependency_agreements"

      module_function

      # { need: [...], give: [...] } for the project and the projects below it.
      def for(project, user)
        ids = [project.id] + project.descendants.pluck(:id)
        mine = ::WorkPackage.visible(user).where(project_id: ids).select(:id)
        relations = ::Relation.where(relation_type: TYPES).where(from_id: mine)
                              .or(::Relation.where(relation_type: TYPES).where(to_id: mine))
                              .includes(from: %i[project sprint status], to: %i[project sprint status]).to_a
        agreements = agreements_read
        rows = relations.filter_map { |relation| row(relation, agreements, user) }
        { need: rows.select { |r| ids.include?(r[:needer].project_id) }.sort_by { |r| ORDER[r[:state]] },
          give: rows.select { |r| ids.include?(r[:provider].project_id) && !ids.include?(r[:needer].project_id) }.sort_by { |r| ORDER[r[:state]] } }
      end

      ORDER = { late: 0, tight: 1, planned: 2, delivered: 3 }.freeze

      def row(relation, agreements, user)
        needer, provider = relation.relation_type == "follows" ? [relation.from, relation.to] : [relation.to, relation.from]
        return nil unless needer && provider && needer.visible?(user) && provider.visible?(user)

        provider_end = provider.sprint&.finish_date || provider.due_date
        needed_by = needer.sprint&.start_date || needer.start_date || needer.due_date
        slack = Pi.slack(provider_end, needed_by)
        state = provider.status&.is_closed ? :delivered : slack[:state]
        { relation:, needer:, provider:, provider_end:, needed_by:, slack: slack[:slack], state:,
          agreement: agreements[relation.id.to_s] || "agreed" }
      end

      def agreements_read
        Attributes.read.fetch(KEY, {}).to_h
      end

      def agree!(relation, value = "agreed")
        settings = Attributes.read
        settings[KEY] = settings.fetch(KEY, {}).to_h.merge(relation.id.to_s => value)
        Setting.plugin_openproject_planniq = settings
      end

      # The delivering side agrees: whoever may edit work items in the provider's project.
      def may_agree?(relation, user)
        provider = relation.relation_type == "follows" ? relation.to : relation.from
        provider && user.allowed_in_project?(:edit_work_packages, provider.project)
      end
    end
  end
end
