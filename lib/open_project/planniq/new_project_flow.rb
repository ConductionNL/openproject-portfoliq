# frozen_string_literal: true

module OpenProject
  module Planniq
    # New project as the twin's OpCreateProject draws it (change portfolio-levels-and-hierarchy): first what you create
    # and the way of working, on planniq's page, then OpenProject's own wizard for the template, name and attributes.
    #
    # Rails callbacks on OpenProject's ProjectsController, added in to_prepare; no core file is changed:
    # - new: a bare /projects/new (no wizard step, no template, not coming from planniq's page) sends the person to
    #   planniq's page first. OpenProject's routes always set workspace_type (/projects, /programs and /portfolios
    #   each have their own new), so that parameter says nothing about where the person came from.
    # - create: the choice kept in the session gives the new workspace its level and way of working, unless the person
    #   set them in the wizard; the session is cleared when the workspace is saved.
    module NewProjectFlow
      SESSION_KEY = :planniq_new_project

      # Holds the choice for the length of one request, so the Project callback can read it.
      class Pending < ActiveSupport::CurrentAttributes
        attribute :choice
      end

      def self.install!
        controller = ::ProjectsController
        return if controller.include?(ControllerCallbacks)

        controller.include(ControllerCallbacks)
      end

      # What planniq's page sends on: OpenProject's wizard with the workspace type, and the choice for the session.
      def self.wizard_params(choice:, way:, portfolio_level: :portfolio, parent_id: nil)
        workspace_type, level = WaysOfWorking.result(choice:, way:, portfolio_level:)
        { workspace_type:, parent_id: parent_id.presence }.compact.merge(chosen: "1").tap do |params|
          params[:planniq_choice] = { "level" => level&.to_s, "way" => way.to_s }
        end
      end

      # What the hierarchy says of a choice, or nil. Said on the first page: OpenProject's wizard shows no base error
      # on its last step, so there the person would be left with an empty form.
      def self.refusal(choice:, way:, portfolio_level: :portfolio, parent_id: nil)
        workspace_type, level = WaysOfWorking.result(choice:, way:, portfolio_level:)
        kind = %w[portfolio program].include?(workspace_type.to_s) ? workspace_type : level
        Hierarchy.error(kind:, parent: Attributes.kind_of(parent_id.presence && ::Project.find_by(id: parent_id)))
      end

      module ControllerCallbacks
        def self.included(base)
          base.before_action :planniq_choose_first, only: :new
          base.before_action :planniq_hold_choice, only: :create
          base.after_action :planniq_forget_choice, only: :create
        end

        private

        def planniq_choose_first
          return if params[:workspace_type].to_s != "project"
          return if %i[step template_id chosen].any? { |key| params[key].present? }

          # Projects with the New project dialog open (change projects-list).
          redirect_to projects_path(new: 1, parent_id: params[:parent_id].presence)
        end

        def planniq_hold_choice
          Pending.choice = session[SESSION_KEY]
        end

        def planniq_forget_choice
          session.delete(SESSION_KEY) if response.redirect?
        end
      end

      # Included in Project: gives a new workspace the level and way of working that were chosen, before validation, so
      # the hierarchy rules see them.
      module ProjectDefaults
        def self.included(base)
          base.before_validation :planniq_apply_choice, on: :create
        end

        private

        def planniq_apply_choice
          choice = Pending.choice
          return if choice.blank?

          settings = Attributes.read
          Attributes.assign(self, :level, choice["level"], settings) if choice["level"].present? && Attributes.value_key(self, :level, settings).nil?
          Attributes.assign(self, :way, choice["way"], settings) if choice["way"].present? && Attributes.value_key(self, :way, settings).nil?
        end
      end
    end
  end
end
