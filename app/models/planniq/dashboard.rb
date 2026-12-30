# frozen_string_literal: true

module Planniq
  # A report dashboard (change reports): its widgets in order and size; personal, shared with everyone, or shared with
  # the members of a project, whose figures it then shows.
  class Dashboard < ::ApplicationRecord
    self.table_name = "planniq_dashboards"

    belongs_to :user, class_name: "::User", optional: true
    belongs_to :project, class_name: "::Project", optional: true

    validates :name, presence: true, length: { maximum: 120 }

    # The dashboards a person sees: their own, the shared ones, and those of projects they can see.
    def self.visible_to(user)
      projects = ::Project.visible(user).select(:id)
      where(user_id: user.id).or(where(shared: true, project_id: nil)).or(where(shared: true, project_id: projects))
    end

    def editable_by?(user) = user.admin? || user_id == user.id
  end
end
