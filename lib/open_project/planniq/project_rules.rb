# frozen_string_literal: true

module OpenProject
  module Planniq
    # Included in OpenProject's Project in to_prepare. It adds, without patching core:
    # - a validation of the hierarchy (Hierarchy), on create and on every change of parent or level, after OpenProject's
    #   own rules for portfolios and programs;
    # - the modules of the way of working, switched on once when a workspace is created with a way of working.
    module ProjectRules
      def self.included(base)
        base.validate :planniq_hierarchy
        base.after_create :planniq_switch_on_modules
        base.after_update :planniq_switch_on_a_later_way
      end

      private

      def planniq_hierarchy
        settings = Attributes.read
        message = Hierarchy.error(kind: Attributes.kind_of(self, settings), parent: Attributes.kind_of(parent, settings))
        errors.add(:base, I18n.t("planniq.hierarchy.#{message}")) if message
      end

      # A project that was there before the plugins, or was made without a way, gets one later in its attributes: its
      # phases and modules follow once, when it has no phases yet.
      def planniq_switch_on_a_later_way
        key = Attributes.value_key(self, :way)
        return if key.nil? || LifeCycle.phases_for(key).empty? || ::Project::Phase.where(project_id: id, active: true).exists?

        planniq_switch_on_modules
      end

      # Adds the modules of the way of working to what the workspace already has; it removes nothing, so a template's
      # modules stay. Afterwards an administrator changes modules as usual.
      def planniq_switch_on_modules
        way = WaysOfWorking.way(Attributes.value_key(self, :way)) if Attributes.value_key(self, :way)
        return unless way

        self.enabled_module_names = (enabled_module_names | way.modules)
        # And its phases or stages on OpenProject's project life cycle (change project-overview).
        LifeCycle.activate!(self, way.key) if defined?(LifeCycle)
      rescue StandardError => e
        Rails.logger.error("[openproject-planniq] The modules of the way of working were not switched on: #{e.class}: #{e.message}")
      end
    end
  end
end
