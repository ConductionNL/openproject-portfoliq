# frozen_string_literal: true

require_relative "test_helper"
require "open_project/planniq/packages"

class PackagesTest < Minitest::Test
  LIST = [{ "name" => "core", "type" => "container", "version" => "1.0", "created_at" => "2026-10-01T10:00:00Z" },
          { "name" => "core", "type" => "container", "version" => "1.1", "created_at" => "2026-10-02T10:00:00Z" },
          { "name" => "conf", "type" => "generic", "version" => "a", "created_at" => "2026-09-01T10:00:00Z" }].freeze
  P = OpenProject::Planniq::Packages

  def test_a_card_per_package_with_its_latest_version
    cards = P.cards(LIST)
    assert_equal %w[core conf], cards.map { |c| c[:name] }
    assert_equal "1.1", cards.first[:latest]
    assert_equal 2, cards.first[:count]
  end

  def test_what_to_type_depends_on_the_kind
    assert_equal "docker pull code.example/acme/core:1.1", P.pull("container", host: "code.example", owner: "acme", name: "core", version: "1.1")
    assert_nil P.pull("generic", host: "code.example", owner: "acme", name: "conf", version: "a")
  end

  def test_versions_carry_what_the_pipeline_said_and_where_they_run
    rows = P.versions(LIST, { %w[core 1.1] => { run: "Run #2", alerts: 1 } }, { "1.1" => ["test"] })
    assert_equal "1.1", rows.first[:version]
    assert_equal "Run #2", rows.first[:run]
    assert_equal ["test"], rows.first[:runs_on]
    assert_empty rows.last[:runs_on]
  end

  def test_the_newest_version_with_insides_shows
    rows = [{ version: "2", inside: {} }, { version: "1", inside: { "components" => 3 } }]
    assert_equal "1", P.inside(rows)[:version]
  end
end
