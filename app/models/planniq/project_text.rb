# frozen_string_literal: true

module Planniq
  # A person's own text on a project's Overview (16 November 2026, design-system ADR 0039): the Text widget, written in
  # place, kept per person per project.
  class ProjectText < ::ApplicationRecord
    self.table_name = "planniq_project_texts"

    belongs_to :user, class_name: "::User"
    belongs_to :project, class_name: "::Project"

    def self.for(user, project) = find_or_initialize_by(user_id: user.id, project_id: project.id)
  end
end
