# frozen_string_literal: true

require "date"

module OpenProject
  module Planniq
    # The critical path of a plan (OpGantt): the items that cannot slip a day without moving the end of the project.
    # OpenProject has no such view, so it is worked out here from the dates and the follows relations: going back from
    # the last finish, an item's latest finish is the latest start of what follows it, less one day. An item with no
    # room left is critical; an item that is already too late has less than none and counts too. Plain Ruby.
    module CriticalPath
      Item = Struct.new(:id, :start, :finish, keyword_init: true) do
        def days = (finish - start).to_i + 1
      end

      # items: Item with both dates. links: [[item before, item after], ...] by id. Returns the ids, earliest first.
      def self.ids(items, links)
        return [] if items.empty?

        by_id = items.to_h { |item| [item.id, item] }
        after = links.each_with_object(Hash.new { |h, k| h[k] = [] }) do |(before, later), map|
          map[before] << later if by_id.key?(before) && by_id.key?(later)
        end
        last = items.map(&:finish).max
        known = {}
        latest = lambda do |id, seen|
          next known[id] if known.key?(id)
          next last if seen.include?(id)

          known[id] = after[id].map { |later| latest.call(later, seen + [id]) - by_id[later].days }.min || last
        end
        items.select { |item| latest.call(item.id, []) <= item.finish }.sort_by { |item| [item.start, item.finish, item.id] }.map(&:id)
      end

      # The critical items of a project that this person can see. Items with children take their dates from those, so
      # they are left out. Needs Rails.
      def self.for_project(project, user)
        rows = ::WorkPackage.visible(user).where(project:).where.not(due_date: nil).pluck(:id, :start_date, :due_date)
        parents = ::WorkPackage.where(parent_id: rows.map(&:first)).distinct.pluck(:parent_id)
        items = rows.reject { |id, _, _| parents.include?(id) }.map { |id, start, due| Item.new(id:, start: start || due, finish: due) }
        ids = items.map(&:id)
        links = ::Relation.where(relation_type: "follows", from_id: ids, to_id: ids).pluck(:to_id, :from_id)
        list = self.ids(items, links)
        { ids: list, count: list.length, finish: items.map(&:finish).max&.iso8601 }
      end
    end
  end
end
