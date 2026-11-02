# frozen_string_literal: true

require "test_helper"
require "date"
require "time"
require "open_project/planniq/collaborate"

# Meetings, wiki and news (change meetings-wiki-news): the month, Join, and the minutes with their actions.
class CollaborateTest < Minitest::Test
  C = OpenProject::Planniq::Collaborate

  def test_the_month_starts_on_monday
    weeks = C.month(Date.new(2026, 11, 14))
    assert_equal Date.new(2026, 10, 26), weeks.first.first
    assert_equal Date.new(2026, 12, 6), weeks.last.last
    assert(weeks.all? { |w| w.length == 7 })
  end

  def test_join_from_ten_minutes_before_until_the_end
    start = Time.utc(2026, 11, 2, 10, 0)
    assert C.join?(start, 60, now: Time.utc(2026, 11, 2, 9, 52))
    assert C.join?(start, 60, now: Time.utc(2026, 11, 2, 10, 59))
    refute C.join?(start, 60, now: Time.utc(2026, 11, 2, 9, 49))
    refute C.join?(start, 60, now: Time.utc(2026, 11, 2, 11, 1))
  end

  def test_actions_are_outcomes_that_say_so
    assert C.action?("Action: Tom sends the OIDC settings")
    assert C.action?("action - book the room")
    refute C.action?("We agreed on Keycloak")
    assert_equal "Tom sends the OIDC settings", C.action_subject("Action: Tom sends the OIDC settings\nby Friday")
  end

  def test_the_minutes
    text = C.minutes_text(date: "2 November 2026", participants: ["Olivia Brandt", "Tom Achterberg"],
                          items: [{ title: "Single sign-on", notes: "Realm is ready.",
                                    outcomes: [{ kind: "decision", notes: "Keycloak for all districts" },
                                               { kind: "work_package", notes: "Action: Tom sends the settings", work_package_id: 58_440 }] }])
    assert_includes text, "## Single sign-on"
    assert_includes text, "- **Decision:** Keycloak for all districts"
    assert_includes text, "- **Action:** Tom sends the settings (##58440)"
    assert_equal "Minutes Weekly, 2 November 2026", C.minutes_title("Weekly", Date.new(2026, 11, 2))
  end
end
