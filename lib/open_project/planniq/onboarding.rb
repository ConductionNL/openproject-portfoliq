# frozen_string_literal: true

module OpenProject
  module Planniq
    # Onboarding (change onboarding, ADR 0023; OpOnboarding, OpOnboardingProjects, OpOnboardingProject,
    # OpOnboardingAccount): the welcome for a new person, the tour of tips over Home, Projects, a project and Account
    # settings with Back, Next and Skip, and the getting-started checklist that ticks itself off. Plain Ruby, tested
    # without Rails; OnboardingPages keeps the state per person and checks the list.
    module Onboarding
      # The tour: each step is on a page (a path pattern, "{project}" for the person's first project) and points at
      # an element of it (a CSS selector; the page itself when nothing matches).
      STEPS = [
        { key: "home_work", page: "/", target: "[data-test-selector='planniq-home'] .planniq-widget, .planniq-home" },
        { key: "home_checklist", page: "/", target: "[data-test-selector='planniq-onboarding-checklist']" },
        { key: "projects", page: "/projects", target: ".planniq-projects, #projects-table, main table" },
        { key: "project", page: "/projects/{project}", target: ".planniq-overview, #content" },
        { key: "account", page: "/my/account", target: "#menu-sidebar, #content" }
      ].freeze
      CHECKS = %w[ways tour avatar notifications hours].freeze
      # Who is new: an account younger than this many days gets the welcome and the checklist.
      NEW_DAYS = 14

      class << self
        # Where a tour { step:, done: } stands after a move: next, back or skip. Skip and the last Next end it.
        def move(state, action)
          step = state[:step].to_i
          case action.to_s
          when "next" then step + 1 >= STEPS.length ? { step:, done: true } : { step: step + 1, done: false }
          when "back" then { step: [step - 1, 0].max, done: false }
          when "skip" then { step:, done: true }
          else { step:, done: state[:done] ? true : false }
          end
        end

        # The step to show on a page, or nil: the tour is not done and its step belongs to this path.
        def step_for(state, path, project: nil)
          return nil if state.nil? || state[:done] || !state[:started]

          step = STEPS[state[:step].to_i]
          step && page(step, project) == normalise(path) ? step : nil
        end

        # The page of a step, with the person's project filled in.
        def page(step, project) = step[:page].sub("{project}", project.to_s)

        # The checklist from what the person did: [{ key:, done: }], and how many are done.
        def checklist(facts)
          items = CHECKS.map { |key| { key:, done: facts[key.to_sym] ? true : false } }
          { items:, done: items.count { |i| i[:done] }, total: items.length }
        end

        def new_person?(created, today) = created && (today - created.to_date).to_i < NEW_DAYS

        # The welcome shows to a new person until they take or skip the tour.
        def welcome?(state, new_person: true) = new_person && (state.nil? || (!state[:started] && !state[:done]))

        private

        def normalise(path) = path.to_s.sub(%r{/+\z}, "").then { |p| p.empty? ? "/" : p }
      end
    end
  end
end
