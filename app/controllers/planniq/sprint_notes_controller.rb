# frozen_string_literal: true

module Planniq
  # Capacity, goal met and the retrospective action of a sprint (change boards-backlogs-teams, OpSprints), for whoever
  # may create sprints in the team.
  class SprintNotesController < ::ApplicationController
    no_authorization_required! :update

    def update
      project = ::Project.visible.find(params[:project_id])
      deny_access and return unless User.current.allowed_in_project?(:create_sprints, project)

      sprint = ::Sprint.for_project(project).find(params[:sprint_id])
      note = ::Planniq::SprintNote.for(sprint)
      note.assign_attributes(capacity: params[:capacity].presence&.to_i, retro_action: params[:retro_action].presence,
                             goal_met: params.key?(:goal_met) ? params[:goal_met] == "1" : note.goal_met)
      flash[note.save ? :notice : :error] = note.errors.any? ? note.errors.full_messages.to_sentence : t("planniq.agile.note_saved", name: sprint.name)
      redirect_to project_backlogs_sprints_path(project)
    end
  end
end
