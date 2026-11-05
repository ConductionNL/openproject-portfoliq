# frozen_string_literal: true

module OpenProject
  module Planniq
    # What the overview of a PRINCE2 project shows: management stages, earned value worked out from them, the six
    # tolerances of the stage, its work packages, checkpoint reports and the project board. Nil without stages. Needs Rails.
    module WaterfallPages
      def self.load(project, user, today: Date.today)
        stages = ::Planniq::Stage.of(project).to_a
        return nil if stages.empty?

        register = ::Planniq::RegisterItem.of(project)
        { stages:, current: Agifall.current(stages), ev: EarnedValue.compute(stages, today:),
          tolerances: register["tolerance"] || [], roles: AgifallPages.roles(project),
          packages: packages(project, user), checkpoints: ::Planniq::Checkpoint.of(project).limit(6).to_a }
      end

      def self.packages(project, user)
        ::WorkPackage.visible(user).where(project:).joins(:type).where(types: { name: "Work package" })
                     .includes(:status, :assigned_to).order(:due_date, :id).to_a
      end
    end
  end
end
