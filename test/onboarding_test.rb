# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/onboarding"

# Onboarding (change onboarding): the tour's moves, the step on a page, the checklist and the welcome.
class OnboardingTest < Minitest::Test
  O = OpenProject::Planniq::Onboarding

  def test_next_back_and_skip
    assert_equal({ step: 1, done: false }, O.move({ step: 0 }, "next"))
    assert_equal({ step: 0, done: false }, O.move({ step: 0 }, "back"))
    assert_equal({ step: 2, done: true }, O.move({ step: 2 }, "skip"))
    last = O::STEPS.length - 1
    assert_equal({ step: last, done: true }, O.move({ step: last }, "next"), "the last Next ends the tour")
  end

  def test_skip_the_tour_and_it_does_not_show_again
    state = O.move({ step: 1, started: true }, "skip").merge(started: true)
    assert_nil O.step_for(state, "/")
    refute O.welcome?(state)
  end

  def test_the_step_of_a_page
    state = { step: 0, started: true, done: false }
    assert_equal "home_work", O.step_for(state, "/")[:key]
    assert_nil O.step_for(state, "/projects")
    assert_equal "project", O.step_for({ step: 3, started: true }, "/projects/team-lyon/", project: "team-lyon")[:key]
    assert_nil O.step_for({ step: 0 }, "/"), "not before the person takes the tour"
  end

  def test_checklist_and_welcome
    list = O.checklist(tour: true, avatar: true)
    assert_equal 2, list[:done]
    assert_equal 5, list[:total]
    assert O.welcome?(nil)
    assert O.welcome?({ step: 0, started: false, done: false })
    refute O.welcome?({ step: 0, started: true, done: false })
    refute O.welcome?(nil, new_person: false), "not for people who were here before"
    assert O.new_person?(Date.new(2026, 11, 1), Date.new(2026, 11, 2))
    refute O.new_person?(Date.new(2026, 9, 17), Date.new(2026, 11, 2))
  end
end
