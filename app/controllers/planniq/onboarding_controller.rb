# frozen_string_literal: true

module Planniq
  # Onboarding (change onboarding): Take the tour, Back, Next and Skip, and the Ways of working of the checklist.
  # Only the person's own state.
  class OnboardingController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :tour, :ways

    def tour
      action = %w[start next back skip].include?(params[:move].to_s) ? params[:move].to_s : "next"
      redirect_to OpenProject::Planniq::OnboardingPages.move!(User.current, action)
    end

    def ways
      redirect_to OpenProject::Planniq::OnboardingPages.ways!(User.current)
    end
  end
end
