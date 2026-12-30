# frozen_string_literal: true

module Planniq
  # What a pipeline reports about a version in Forgejo's registry (OpPackages).
  class PackageVersion < ::ApplicationRecord
    self.table_name = "planniq_package_versions"

    validates :repo, :package, :version, presence: true
  end
end
