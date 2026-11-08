# frozen_string_literal: true

module OpenProject
  module Planniq
    # IDs with the type's prefix (OpAdminTypes, ADR 0035): each prefix counts on its own, and a key result counts under
    # its goal. Every work item has a letter (8 November 2026): # is for projects and teams. OpenProject's #number stays
    # underneath every key, so links and mentions keep working. format is plain Ruby; the rest needs Rails.
    module ItemKeys
      PREFIXES = { "Goal" => "G", "Key result" => "KR", "Request" => "REQ", "Epic" => "E", "Capability" => "C", "Feature" => "F",
                   "Service request" => "SD", "Deliverable" => "DL", "Risk" => "R", "Issue" => "I", "Decision" => "D",
                   "Change request" => "CR", "User story" => "US", "Task" => "T", "Bug" => "B", "Milestone" => "M",
                   "Impediment" => "IM", "Retro action" => "RA", "Sprint change" => "SC", "PI objective" => "PO", "Enabler" => "EN",
                   "Summary task" => "ST", "Incident" => "INC", "Access" => "AC", "Idea" => "IDEA", "Change" => "CH", "Phase" => "PH" }.freeze
      STORE = :planniq_item_keys
      PREFIX_FORMAT = /\A[A-Z]{1,4}\z/
      KEY_FORMAT = /\A[A-Za-z]{1,4}-?\d+(\.\d+)?\z/

      class << self
        # The prefix of a type: the board's, or the one given under Administration.
        def prefix(type_name) = PREFIXES[type_name.to_s] || custom_prefixes[type_name.to_s]

        def format(prefix, number, head: nil)
          case prefix
          when "KR" then head ? "KR-#{head}.#{number}" : "KR-#{number}"
          when "WP" then "WP#{head || 1}.#{number}"
          else "#{prefix}-#{number}"
          end
        end

        # The next free number after the ones in a scope.
        def following(numbers) = numbers.compact.max.to_i + 1

        # Whether a search looks like a key; WP1.1 has no dash, so one is not needed.
        def key?(text) = text.to_s.strip.match?(KEY_FORMAT)

        # The ID of a work item, or of an id: G-1, or #123 for a type without a prefix.
        def of(item)
          id = item.respond_to?(:id) ? item.id : item
          keys.fetch(id.to_i) { "##{id}" }
        end

        # A search for a key opens that work item. Goes on OpenProject's search page; the top bar's list has it from
        # item_keys/lookup.
        def install!
          return unless defined?(::SearchController) && !::SearchController.include?(SearchCallbacks)

          ::SearchController.include(SearchCallbacks)
          ::SearchController.before_action(:planniq_key_search, only: :index)
        end

        # Gives a work item its key, or a new one when its type changed.
        def assign!(wp)
          wanted = prefix(wp.type&.name)
          record = ::Planniq::ItemKey.find_by(work_package_id: wp.id)
          return record if record&.prefix == wanted
          return record&.destroy && forget unless wanted

          record&.destroy
          head, scope = place(wanted, wp)
          number = following(::Planniq::ItemKey.where(prefix: wanted, scope:).pluck(:number))
          forget
          ::Planniq::ItemKey.create!(work_package_id: wp.id, prefix: wanted, scope:, head:, number:, key: self.format(wanted, number, head:))
        end

        # Every work item in order of its number, for a first start.
        def fill!
          types = ::Type.where(name: PREFIXES.keys).pluck(:id)
          ::WorkPackage.where(type_id: types).includes(:type, :parent).order(:id).find_each { |wp| assign!(wp) }
        end

        # The work item of a key, for the address /items/G-1. A work package's key counts per project, so the same key
        # can stand for several: the newest visible one opens.
        def find(key)
          ::Planniq::ItemKey.where(key: key.to_s.upcase).order(id: :desc).map(&:work_package).find(&:visible?)
        end

        private

        def custom_prefixes
          return {} unless defined?(::Planniq::CustomType)

          ::Planniq::CustomType.joins(:type).pluck("types.name", :prefix).to_h
        end

        def keys = RequestStore.store[STORE] ||= ::Planniq::ItemKey.pluck(:work_package_id, :key).to_h

        def forget = RequestStore.store.delete(STORE)

        # [head, scope] of a new key: a key result stands under its goal, a work package under its parent.
        def place(wanted, wp)
          case wanted
          when "KR"
            goal = wp.parent && ::Planniq::ItemKey.find_by(work_package_id: wp.parent_id, prefix: "G")
            goal ? [goal.number, "goal-#{goal.number}"] : [nil, ""]
          when "WP"
            scope = "project-#{wp.project_id}-#{wp.parent_id.to_i}"
            same = ::Planniq::ItemKey.where(prefix: "WP", scope:).pick(:head)
            [same || following(::Planniq::ItemKey.where(prefix: "WP").where("scope LIKE ?", "project-#{wp.project_id}-%").pluck(:head)), scope]
          else [nil, ""]
          end
        end
      end

      # A search that is a key goes straight to the work item.
      module SearchCallbacks
        private

        def planniq_key_search
          question = params[:q].to_s.strip
          return unless ItemKeys.key?(question)

          wp = ItemKeys.find(question.upcase)
          redirect_to work_package_path(wp) if wp
        end
      end

      # A new work item gets its key; a change of type gives a new one.
      module Hooks
        def self.included(base)
          base.after_commit :planniq_item_key, on: :create
          base.after_commit :planniq_item_key_changed, on: :update
        end

        private

        def planniq_item_key = ItemKeys.assign!(self)

        def planniq_item_key_changed
          ItemKeys.assign!(self) if saved_change_to_type_id?
        end
      end
    end
  end
end
