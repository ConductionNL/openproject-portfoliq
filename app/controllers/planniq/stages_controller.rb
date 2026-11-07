# frozen_string_literal: true

module Planniq
  # The stages of an Agifall project: their dates, tolerances and cost, kept by whoever may edit the project. Closing
  # a stage is the project board's decision at the end stage review; the next one then runs.
  class StagesController < ::ApplicationController
    TOLERANCE_STATES = %w[ok watch out].freeze
    FIELDS = %i[name delivers starts_on ends_on tolerance_days tolerance_percent budget actual_cost forecast_cost progress gate].freeze

    before_action :require_login
    before_action :find_stage_project
    before_action :require_edit
    before_action :find_stage, only: %i[update destroy close reopen]
    no_authorization_required! :index, :create, :update, :destroy, :close, :reopen, :update_tolerance, :add_checkpoint

    def index
      @stages = ::Planniq::Stage.of(@project).to_a
      @current = OpenProject::Planniq::Agifall.current(@stages)
      @waterfall = OpenProject::Planniq::WaysOfWorking.staged?(OpenProject::Planniq::Attributes.value_key(@project, :way))
      @tolerances = @waterfall ? ::Planniq::RegisterItem.where(project: @project, kind: "tolerance").order(:position, :id).to_a : []
      @checkpoints = @waterfall ? ::Planniq::Checkpoint.of(@project).limit(6).to_a : []
      render layout: "base"
    end

    def update_tolerance
      row = ::Planniq::RegisterItem.where(project: @project, kind: "tolerance").find(params[:id])
      values = params.require(:tolerance).permit(:detail, :note, :state)
      values[:state] = row.state unless TOLERANCE_STATES.include?(values[:state])
      row.update!(values)
      flash[:notice] = t("planniq.overview.agifall.saved", name: row.name)
      redirect_to planniq_stages_path(@project), status: :see_other
    end

    def add_checkpoint
      values = params.require(:checkpoint).permit(:package, :reported_on, :done, :next_work, :issues, :tolerance, :warning)
      report = ::Planniq::Checkpoint.new(values.merge(project: @project, author: User.current.name))
      if report.save
        flash[:notice] = t("planniq.overview.agifall.saved", name: report.package)
      else
        flash[:error] = t("planniq.overview.agifall.errors.checkpoint")
      end
      redirect_to planniq_stages_path(@project), status: :see_other
    end

    def create
      stage = ::Planniq::Stage.new(stage_params.merge(project: @project, position: ::Planniq::Stage.of(@project).maximum(:position).to_i + 1))
      report(stage.save, stage)
    end

    def update = report(@stage.update(stage_params), @stage)

    def destroy
      if @stage.closed_on
        flash[:error] = t("planniq.overview.agifall.errors.closed")
      else
        @stage.destroy
        flash[:notice] = t("planniq.overview.agifall.removed", name: @stage.name)
      end
      redirect_to planniq_stages_path(@project), status: :see_other
    end

    def close
      stages = ::Planniq::Stage.of(@project).to_a
      stage = stages.find { |row| row.id == @stage.id }
      if OpenProject::Planniq::Agifall.closable?(stage, OpenProject::Planniq::Agifall.current(stages))
        stage.update!(closed_on: Date.today)
        flash[:notice] = t("planniq.overview.agifall.closed", name: stage.name)
      else
        flash[:error] = t("planniq.overview.agifall.errors.not_running")
      end
      redirect_to planniq_stages_path(@project), status: :see_other
    end

    def reopen
      stages = ::Planniq::Stage.of(@project).to_a
      stage = stages.find { |row| row.id == @stage.id }
      if OpenProject::Planniq::Agifall.reopenable?(stage, stages)
        stage.update!(closed_on: nil)
        flash[:notice] = t("planniq.overview.agifall.reopened", name: stage.name)
      else
        flash[:error] = t("planniq.overview.agifall.errors.not_last")
      end
      redirect_to planniq_stages_path(@project), status: :see_other
    end

    private

    def report(saved, stage)
      if saved
        flash[:notice] = t("planniq.overview.agifall.saved", name: stage.name)
      else
        flash[:error] = stage.errors.details.flat_map { |field, list| list.map { |e| message(field, e[:error]) } }.join(" ")
      end
      redirect_to planniq_stages_path(@project), status: :see_other
    end

    def message(field, error)
      key = error.is_a?(Symbol) && field == :base ? error : :name
      t("planniq.overview.agifall.errors.#{key}")
    end

    def stage_params = params.require(:stage).permit(*FIELDS)

    def find_stage_project
      @project = ::Project.visible.find(params[:project_id])
    end

    def require_edit
      deny_access unless User.current.allowed_in_project?(:edit_project, @project)
    end

    def find_stage
      @stage = ::Planniq::Stage.of(@project).find(params[:id])
    end
  end
end
