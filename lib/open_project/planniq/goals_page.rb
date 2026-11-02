# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The Goals page and a goal's page (change goals): goals as cards with a progress ring from their key results,
    # status, horizon, owner, key results with bars, the portfolios, trains and projects that move them and the
    # latest check-in; the EC tabs Key results, Leads and contributes and Check-ins; a goal's page with its key
    # results as cards, the tree of work under it and its dependencies. The rules are in Goals. Needs Rails.
    module GoalsPage
      class << self
        # The measure fields of a key result, made when missing. Safe to run again.
        def seed!
          settings = Attributes.read
          Goals::FIELDS.each do |key, (name, format)|
            field = ::WorkPackageCustomField.find_by(id: settings[key]) || ::WorkPackageCustomField.find_by(name:, field_format: format) ||
                    ::WorkPackageCustomField.create!(name:, field_format: format, is_for_all: true, is_required: false)
            missing = ::TypeVariant.where.not(id: field.type_variant_ids).to_a
            field.type_variants << missing if missing.any?
            settings[key] = field.id
          end
          [Goals::GOAL, Goals::KEY_RESULT].each do |name|
            ::Type.find_by(name:) || ::Type.create!(name:, position: ::Type.maximum(:position).to_i + 1, is_in_roadmap: true)
          end
          Setting.plugin_openproject_planniq = settings
          settings
        end

        def load(user, tab)
          # In the order they were made, so G-1 is the oldest goal (OpGoals).
          goals = ::WorkPackage.visible(user).joins(:type).where(types: { name: Goals::GOAL }).includes(:project, :status, :assigned_to).order(:id).to_a
          cards = cards(user, goals)
          data = { tab:, goals: cards, new_goal: new_goal(user) }
          data[:check_ins] = ::Planniq::CheckIn.where(work_package_id: goals.map(&:id), date: (Date.today - (Goals::WEEKS * 7))..)
                                               .includes(:user, :work_package).order(date: :desc, id: :desc).to_a if tab == "check_ins"
          data
        end

        # One goal with everything its page shows.
        def goal(wp, user)
          card = cards(user, [wp]).first
          descendants = ::WorkPackage.visible(user).where(id: wp.descendants.select(:id)).includes(:type, :status, :project, :assigned_to).to_a
          relations = ::Relation.where(from_id: wp.id).or(::Relation.where(to_id: wp.id)).includes(:from, :to).to_a
          card.merge(tree: tree(wp, descendants), relations:,
                     check_ins: ::Planniq::CheckIn.where(work_package: wp).includes(:user).order(date: :desc, id: :desc).to_a)
        end

        def goal?(wp) = wp&.type&.name == Goals::GOAL

        private

        # Where "New goal" makes one: the first portfolio the person may add work items to, with the Goal type.
        def new_goal(user)
          type = ::Type.find_by(name: Goals::GOAL)
          project = ::Project.visible(user).active.where(workspace_type: "portfolio").order(:name)
                             .find { |p| user.allowed_in_project?(:add_work_packages, p) && p.project_types.exists?(type_id: type.id) }
          type && project ? { project:, type: } : nil
        end

        # The cards: [{ goal:, percent:, status:, horizon:, results: [{ wp:, percent:, text: }], links:, check_in: }].
        def cards(user, goals)
          return [] if goals.empty?

          settings = Attributes.read
          results = ::WorkPackage.visible(user).where(parent_id: goals.map(&:id)).joins(:type).where(types: { name: Goals::KEY_RESULT })
                                 .includes(:status, :assigned_to).order(:id).to_a
          measures = measures(results.map(&:id), settings)
          links = ::Planniq::GoalLink.where(work_package_id: goals.map(&:id)).includes(:project).to_a.group_by(&:work_package_id)
          check_ins = ::Planniq::CheckIn.where(work_package_id: goals.map(&:id)).includes(:user).order(date: :desc, id: :desc).to_a.group_by(&:work_package_id)
          goals.map do |goal|
            krs = results.select { |r| r.parent_id == goal.id }.map do |kr|
              m = measures[kr.id] || {}
              { wp: kr, percent: Goals.progress(m[:start], m[:current], m[:target]), text: Goals.measure_text(m[:current], m[:target], m[:unit]), **m }
            end
            latest = check_ins[goal.id]&.first
            { goal:, results: krs, percent: Goals.goal_progress(krs.map { |k| k[:percent] }), horizon: Goals.horizon(goal.start_date, goal.due_date),
              status: latest&.status, check_in: latest, links: (links[goal.id] || []).select { |l| l.project.visible?(user) },
              portfolio: goal.project }
          end
        end

        # { work_package_id => { start:, current:, target:, unit: } }.
        def measures(ids, settings)
          return {} if ids.empty?

          keys = { settings["kr_start_field"] => :start, settings["kr_current_field"] => :current,
                   settings["kr_target_field"] => :target, settings["kr_unit_field"] => :unit }.compact
          ::CustomValue.where(customized_type: "WorkPackage", customized_id: ids, custom_field_id: keys.keys).where.not(value: [nil, ""])
                       .pluck(:customized_id, :custom_field_id, :value).each_with_object(Hash.new { |h, k| h[k] = {} }) do |(id, field, value), out|
            key = keys[field]
            out[id][key] = key == :unit ? value : value.to_f
          end
        end

        # The work under a goal in tree order: [{ wp:, level: }].
        def tree(goal, descendants)
          children = descendants.group_by(&:parent_id)
          out = []
          walk = lambda do |parent_id, level|
            (children[parent_id] || []).sort_by(&:id).each do |wp|
              out << { wp:, level: }
              walk.call(wp.id, level + 1)
            end
          end
          walk.call(goal.id, 0)
          out
        end
      end
    end
  end
end
