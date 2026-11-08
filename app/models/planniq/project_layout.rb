# frozen_string_literal: true

module Planniq
  # A person's widgets on a project's Overview (change home): [{ "key" => widget, "size" => size }] in order.
  class ProjectLayout < ::ApplicationRecord
    self.table_name = "planniq_project_layouts"

    belongs_to :user, class_name: "::User"
    belongs_to :project, class_name: "::Project"

    def self.for(user, project) = find_or_initialize_by(user_id: user.id, project_id: project.id)
  end
end
