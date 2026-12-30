# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # Decisions, intake and logs (change decisions-intake). Decisions are work items with a chain of approvers
    # (Planniq::Approval); an outcome writes a note on the work item and, at the end of the chain, closes it, moves a
    # gate's project into its next phase, or decides a requested project. Intake is the board of Request work items
    # with WSJF; logs are a project's risks, issues, decisions and changes. The rules are in Decide. Needs Rails.
    module DecidePages
      IMPACT = %w[Scope Time Cost Baseline Recommendation].freeze

      class << self
        # The work item fields of WSJF and of a risk's rating, made when missing. Safe to run again.
        def seed!
          settings = Attributes.read
          Decide::WSJF_FIELDS.merge(Decide::RISK_FIELDS).each do |key, name|
            field = ::WorkPackageCustomField.find_by(id: settings[key]) || ::WorkPackageCustomField.find_by(name:, field_format: "int") ||
                    ::WorkPackageCustomField.create!(name:, field_format: "int", is_for_all: true, is_required: false)
            missing = ::TypeVariant.where.not(id: field.type_variant_ids).to_a
            field.type_variants << missing if missing.any?
            settings[key] = field.id
          end
          (Decide::DECISION_TYPES + %w[Risk Issue]).each do |name|
            ::Type.find_by(name:) || ::Type.create!(name:, position: ::Type.maximum(:position).to_i + 1, is_in_roadmap: false)
          end
          Decide::INTAKE.each_with_index do |name, i|
            ::Status.find_by(name:) || ::Status.create!(name:, is_closed: %w[Approved Rejected].include?(name), position: ::Status.maximum(:position).to_i + i + 1)
          end
          Setting.plugin_openproject_planniq = settings
          settings
        end

        # The inbox: steps whose turn is the person's, decisions waiting for others that the person asked for or is
        # in, and the log of decided ones.
        def inbox(user)
          approvals = ::Planniq::Approval.includes(:user, work_package: %i[project type status author]).to_a.group_by(&:work_package)
          visible = ::WorkPackage.visible(user).where(id: approvals.keys.map(&:id)).pluck(:id)
          rows = approvals.select { |wp, _| visible.include?(wp.id) }.map do |wp, steps|
            rules = steps.map(&:to_rule)
            { wp:, steps: steps.sort_by(&:position), state: Decide.state(rules), current: Decide.current(rules) }
          end
          requests = requested(user)
          {
            mine: rows.select { |r| r[:state] == :pending && r[:current]&.dig(:user_id) == user.id },
            others: rows.select { |r| (r[:state] == :pending && r[:current]&.dig(:user_id) != user.id) || r[:state] == :changes },
            log: rows.select { |r| %i[approved rejected].include?(r[:state]) }.sort_by { |r| -(r[:steps].map(&:decided_at).compact.max || Time.at(0)).to_i },
            requests: user.admin? ? requests : []
          }
        end

        def decision(wp)
          steps = ::Planniq::Approval.where(work_package: wp).includes(:user, :phase).order(:position).to_a
          rules = steps.map(&:to_rule)
          { wp:, steps:, state: Decide.state(rules), current: Decide.current(rules), attachments: wp.attachments.to_a }
        end

        # Records an outcome of the person whose turn it is. Returns the new state, or nil when it is not their turn.
        def decide!(wp, user, outcome, comment)
          steps = ::Planniq::Approval.where(work_package: wp).order(:position).to_a
          decided = Decide.decide(steps.map(&:to_rule), user.id, outcome)
          return nil unless decided

          step = steps.find { |s| s.id == Decide.current(steps.map(&:to_rule))[:id] }
          ::WorkPackage.transaction do
            step.update!(state: outcome, comment: comment.presence, decided_at: Time.current)
            state = Decide.state(decided)
            note = I18n.t("planniq.decisions.note.#{outcome}", name: user.name, comment: comment.to_s.strip)
            ::WorkPackages::UpdateService.new(user:, model: wp).call(journal_notes: note)
            finish!(wp, steps, state, user) if %i[approved rejected].include?(state)
            WorkflowsPage.resume(wp)
            state
          end
        end

        # Decides a requested project: approved keeps it with its request closed, rejected archives it.
        # What a decision changes, from lines in its description ("Scope: ...", "Time: ...", "Recommendation: ...").
        # { text:, impact: { "Scope" => "..." }, recommendation: }; the text is what is left.
        def impact(wp)
          found = {}
          rest = wp.description.to_s.lines.reject do |line|
            key, value = line.strip.split(": ", 2)
            next false unless IMPACT.include?(key) && value.present?

            found[key] = value
          end
          { text: rest.join.strip, recommendation: found.delete("Recommendation"), impact: found }
        end

        # Who decides a request: an administrator, or the owner of the portfolio it is requested in.
        def decides_request?(project_id, user)
          return true if user.admin?

          project = ::Project.find_by(id: project_id)
          portfolio = project&.ancestors&.find { |p| p.workspace_type == "portfolio" }
          portfolio.present? && Attributes.lead_id(portfolio).to_i == user.id
        end

        def decide_request!(project, user, outcome)
          wp = ::WorkPackage.find_by(id: project.try(:project_creation_wizard_artifact_work_package_id))
          close(wp, user, I18n.t("planniq.decisions.note.#{outcome}", name: user.name, comment: "")) if wp
          if outcome == "rejected"
            project.update_columns(active: false)
          else
            project.update_columns(status_code: ::Project.status_codes["on_track"]) if project.respond_to?(:status_code)
          end
        end

        # The intake board: requests per column with their WSJF.
        def intake(user)
          settings = Attributes.read
          requests = ::WorkPackage.visible(user).joins(:type).where(types: { name: "Request" }).includes(:status, :project, :author).to_a
          values = wsjf_values(requests.map(&:id), settings)
          cards = requests.map do |wp|
            v = values[wp.id] || {}
            { wp:, values: v, wsjf: Decide.wsjf(v[:value], v[:time], v[:risk], v[:size]), brief: Decide.brief(wp.description) }
          end
          { columns: Decide::INTAKE.map { |name| { status: name, cards: cards.select { |c| c[:wp].status&.name == name }.sort_by { |c| -(c[:wsjf] || -1) } } },
            other: cards.reject { |c| Decide::INTAKE.include?(c[:wp].status&.name) }, settings: }
        end

        # A project's logs: { "risks" => [rows], ... } with a risk's rating, and the heat map of the risks.
        def logs(project, user)
          settings = Attributes.read
          # The logs of the project and the projects under it (9 November 2026): a portfolio's log holds what its
          # programs and projects keep.
          wps = ::WorkPackage.visible(user).where(project_id: [project.id] + project.descendants.where(active: true).pluck(:id))
                             .joins(:type).where(types: { name: Decide::LOGS.values })
                             .includes(:type, :status, :assigned_to).order(:id).to_a
          ratings = risk_values(wps.map(&:id), settings)
          roam = roam_values(wps.map(&:id))
          lists = Decide::LOGS.to_h do |key, type|
            [key, wps.select { |wp| wp.type&.name == type }.map { |wp| { wp:, rating: Decide.rating(ratings.dig(wp.id, :probability), ratings.dig(wp.id, :impact)),
                                                                        likelihood: ratings.dig(wp.id, :probability) && Decide.band(ratings.dig(wp.id, :probability)),
                                                                        impact: ratings.dig(wp.id, :impact) && Decide.band(ratings.dig(wp.id, :impact)), roam: roam[wp.id] } }]
          end
          risks = wps.select { |wp| wp.type&.name == "Risk" && !wp.status&.is_closed }.map { |wp| ratings[wp.id] || {} }
          open = wps.select { |wp| wp.type&.name == "Risk" && !wp.status&.is_closed }
          cells = open.group_by { |wp| [Decide.band(ratings.dig(wp.id, :impact)), Decide.band(ratings.dig(wp.id, :probability))] }
          { lists:, heat: Decide.heat_map(risks), cells:, registers: (WaysOfWorking::STAGED + %i[hybrid]).include?(Attributes.value_key(project, :way)) }
        end

        # Makes a chain of approvers for a work item, in order; a gate's chain names its phase.
        def chain!(wp, users, phase: nil)
          users.each_with_index { |u, i| ::Planniq::Approval.create!(work_package: wp, user: u, position: i + 1, phase:) }
        end

        private

        def finish!(wp, steps, state, user)
          if state == :approved
            close(wp, user, nil, status_name: wp.type&.name == "Request" ? "Approved" : nil)
            phase = steps.map(&:phase).compact.first
            through_gate!(phase) if phase
          else
            close(wp, user, nil, status_name: wp.type&.name == "Request" ? "Rejected" : nil)
          end
        end

        def close(wp, user, note, status_name: nil)
          status = (status_name && ::Status.find_by(name: status_name)) || ::Status.where(is_closed: true).order(:position).first
          if status && status.id != wp.status_id
            wp.update_columns(status_id: status.id, updated_at: Time.current)
            WorkflowsPage.status_reached(wp)
          end
          ::WorkPackages::UpdateService.new(user:, model: wp.reload).call(journal_notes: note) if note
        end

        # The project leaves the gate's phase and enters the next one today.
        def through_gate!(phase)
          phases = ::Project::Phase.where(project_id: phase.project_id, active: true).includes(:definition).sort_by { |p| LifeCycle.order_key(p) }
          index = phases.index(phase)
          move = Decide.through_gate(phases.map { |p| { finish: p.finish_date } }, index)
          return unless move

          phase.update_columns(finish_date: move[:gate_finish])
          phases[index + 1].update_columns(start_date: move[:next_start], finish_date: move[:next_finish])
        end

        def requested(user)
          rows = ProjectRows.build(ProjectRows.load(user:, archived: false))[:rows].select { |r| r[:status_key] == :requested }
          ::Project.where(id: rows.map { |r| r[:id] }).to_a
        end

        def wsjf_values(ids, settings)
          ints(ids, settings, { "wsjf_value_field" => :value, "wsjf_time_field" => :time, "wsjf_risk_field" => :risk, "wsjf_size_field" => :size })
        end

        # { work item => its ROAM state } from the list field of that name; empty without the field.
        def roam_values(ids)
          field = ::WorkPackageCustomField.find_by(name: "ROAM")
          return {} if field.nil? || ids.empty?

          options = ::CustomOption.where(custom_field_id: field.id).pluck(:id, :value).to_h
          ::CustomValue.where(customized_type: "WorkPackage", customized_id: ids, custom_field_id: field.id).where.not(value: [nil, ""])
                       .pluck(:customized_id, :value).to_h { |id, value| [id, options[value.to_i]] }
        end

        def risk_values(ids, settings)
          ints(ids, settings, { "probability_field" => :probability, "impact_field" => :impact })
        end

        def ints(ids, settings, keys)
          fields = keys.to_h { |key, name| [settings[key], name] }.compact
          return {} if ids.empty? || fields.empty?

          ::CustomValue.where(customized_type: "WorkPackage", customized_id: ids, custom_field_id: fields.keys).where.not(value: [nil, ""])
                       .pluck(:customized_id, :custom_field_id, :value).each_with_object(Hash.new { |h, k| h[k] = {} }) do |(id, field, value), out|
            out[id][fields[field]] = value.to_i
          end
        end
      end
    end
  end
end
