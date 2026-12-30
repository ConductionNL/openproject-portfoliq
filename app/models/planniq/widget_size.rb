# frozen_string_literal: true

module Planniq
  # What one person dragged the widgets of one page to (see OpenProject::Planniq::WidgetSizes).
  class WidgetSize < ::ApplicationRecord
    self.table_name = "planniq_widget_sizes"

    belongs_to :user, class_name: "::User"

    def self.of(user, page) = where(user_id: user.id, page:).pick(:sizes) || {}

    def self.remember!(user, page, key, size)
      record = find_or_initialize_by(user_id: user.id, page:)
      record.sizes = OpenProject::Planniq::WidgetSizes.merge(record.sizes, key, size)
      record.sizes.empty? ? (record.destroy if record.persisted?) : record.save!
    end
  end
end
