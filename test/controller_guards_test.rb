# frozen_string_literal: true

require_relative "test_helper"

# OpenProject's deny_access gives false, so "deny_access and return" never returns: the page says no and the action goes
# on, up to and including its changes. A check in an action is "return deny_access unless ...".
class ControllerGuardsTest < Minitest::Test
  def test_a_denied_action_stops
    files = Dir[File.expand_path("../app/controllers/**/*.rb", __dir__)]
    refute_empty files
    wrong = files.select { |file| File.read(file).match?(/(deny_access|render_403|render_404)\b[^\n]*\band return\b/) }
    assert_empty wrong
  end
end
