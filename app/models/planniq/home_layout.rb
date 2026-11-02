# frozen_string_literal: true

module Planniq
  # A person's Home (change home): [{ "key" => widget, "size" => size }] in order, and Simple mode.
  class HomeLayout < ::ApplicationRecord
    self.table_name = "planniq_home_layouts"

    belongs_to :user, class_name: "::User"

    def self.for(user) = find_or_initialize_by(user_id: user.id)
  end
end
