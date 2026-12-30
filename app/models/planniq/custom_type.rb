# frozen_string_literal: true

module Planniq
  # The ID prefix, group and place of a type made under Administration; the type itself is OpenProject's.
  class CustomType < ::ApplicationRecord
    self.table_name = "planniq_custom_types"

    belongs_to :type, class_name: "::Type"

    validates :prefix, format: { with: OpenProject::Planniq::ItemKeys::PREFIX_FORMAT }, uniqueness: true
    validates :group, presence: true
    validate { errors.add(:prefix, :taken) if OpenProject::Planniq::ItemKeys::PREFIXES.value?(prefix) }
  end
end
