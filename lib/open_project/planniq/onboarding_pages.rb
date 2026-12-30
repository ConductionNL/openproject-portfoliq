# frozen_string_literal: true

module OpenProject
  module Planniq
    # Onboarding in the running OpenProject (change onboarding): the state per person, the checklist from what they
    # did (their project's Ways of working opened, the tour, a picture, notification settings, hours), the tour bubble
    # on every page through a layout hook, and OpenProject's own first-time modal turned off. The rules are in
    # Onboarding. Needs Rails.
    module OnboardingPages
      WAYS = "Ways of working"

      class << self
        def install!
          ::Setting.singleton_class.prepend(NoDemoTour) unless ::Setting.singleton_class.include?(NoDemoTour)
          return if ::HomescreenHelper.include?(NoOpenProjectTour)

          ::HomescreenHelper.prepend(NoOpenProjectTour)
        end

        def state(user) = ::Planniq::OnboardingState.find_by(user_id: user.id)&.to_rule

        def new_person?(user) = Onboarding.new_person?(user.created_at, Date.today)

        # What Home shows: { welcome:, checklist: } or nil for people who are not new.
        def home(user)
          return nil unless new_person?(user)

          st = state(user)
          list = Onboarding.checklist(facts(user, st))
          { welcome: Onboarding.welcome?(st, new_person: true), checklist: list, project: first_project(user) }
        end

        # Takes a move (start, next, back, skip) and answers the path of the step to go to.
        def move!(user, action)
          record = ::Planniq::OnboardingState.for(user)
          if action == "start"
            record.assign_attributes(step: 0, started: true, done: false)
          else
            out = Onboarding.move(record.to_rule, action)
            record.assign_attributes(step: out[:step], done: out[:done], started: true)
          end
          record.save!
          record.done ? "/" : Onboarding.page(Onboarding::STEPS[record.step], first_project(user)&.identifier)
        end

        # The bubble of the step on this page, or nil.
        def bubble(user, path)
          return nil unless user.logged? && new_person?(user)

          project = first_project(user)
          step = Onboarding.step_for(state(user), path, project: project&.identifier)
          step && { step:, index: Onboarding::STEPS.index(step), total: Onboarding::STEPS.length }
        end

        # Opens the person's Ways of working (and remembers they did).
        def ways!(user)
          ::Planniq::OnboardingState.for(user).tap { |r| r.ways_read_at ||= Time.current }.save!
          project = first_project(user)
          return "/" unless project

          page = project.wiki&.pages&.where("title LIKE ?", "#{WAYS}%")&.first
          page ? "/projects/#{project.identifier}/wiki/#{page.slug}" : "/projects/#{project.identifier}"
        end

        def first_project(user)
          ::Project.visible(user).active.joins(:members).where(members: { user_id: user.id }).order("members.created_at").first
        end

        private

        def facts(user, st)
          record = ::Planniq::OnboardingState.find_by(user_id: user.id)
          { ways: record&.ways_read_at.present?, tour: st&.dig(:done) && st&.dig(:started),
            avatar: user.respond_to?(:local_avatar_attachment) && user.local_avatar_attachment.present?,
            notifications: ::NotificationSetting.where(user:).where("updated_at > created_at + interval '1 second'").exists?,
            hours: ::TimeEntry.where(user:).exists? }
        end
      end

      # OpenProject's first-time modal and its tour stay off: planniq's welcome and tour take their place.
      module NoOpenProjectTour
        def show_onboarding_modal? = false
      end

      # OpenProject's frontend starts its own tour only when the layout says demo projects are available
      # (layouts/_common_head); planniq's tour replaces it, so the layout never says so.
      module NoDemoTour
        def demo_projects_available = false
      end

      # The tour's bubble at the bottom of every page.
      class Hooks < OpenProject::Hook::ViewListener
        render_on :view_layouts_base_body_bottom, partial: "planniq/onboarding/tour"
      end
    end
  end
end
