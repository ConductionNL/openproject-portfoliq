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
      note.assign_attributes(capacity: params[:capacity].presence&.to_i, retro_action: params[:retro_action].presence)
      note.feedback_items = params[:feedback_items].presence&.to_i if params.key?(:feedback_items)
      note.stakeholders = params[:stakeholders].presence if params.key?(:stakeholders)
      if params.key?(:goal_state)
        note.goal_met = { "met" => true, "partly" => false, "not_met" => false }[params[:goal_state]]
        note.goal_partly = params[:goal_state] == "partly"
      end
      flash[note.save ? :notice : :error] = note.errors.any? ? note.errors.full_messages.to_sentence : t("planniq.agile.note_saved", name: sprint.name)
      redirect_to project_backlogs_sprints_path(project)
    end
  end
end
