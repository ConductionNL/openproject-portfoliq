# frozen_string_literal: true

require "test_helper"
require "yaml"

# The plugin loads under plain Ruby and reports about itself without OpenProject, Rails or a database.
class PlanniqTest < Minitest::Test
  P = OpenProject::Planniq

  def test_the_version_is_semantic
    assert_match(/\A\d+\.\d+\.\d+\z/, P::VERSION)
  end

  def test_outside_openproject_nothing_is_running_and_nothing_raises
    assert_nil P::Compatible.running
    assert_nil P::Compatible.tested?
  end

  def test_a_tested_release_is_recognised
    assert P::Compatible.tested?("17.9.1")
    refute P::Compatible.tested?("17.10.0")
  end

  def test_the_health_report_says_what_is_missing
    lines = P::Health.report.lines

    assert_equal "openproject-planniq #{P::VERSION}", lines[0]
    assert_equal "OpenProject not running, not a tested release", lines[1]
    assert_equal "openproject-thematiq not installed", lines[2]
  end

  def test_the_engine_is_only_loaded_inside_rails
    refute defined?(P::Engine)
  end

  def test_every_locale_names_the_plugin
    Dir[File.join(P::ROOT, "config/locales/*.yml")].each do |file|
      locale = YAML.load_file(file)
      lang = locale.keys.first

      refute_empty locale.dig(lang, "plugin_openproject_planniq", "name").to_s, file
    end
  end
end
