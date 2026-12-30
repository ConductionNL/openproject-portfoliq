# frozen_string_literal: true

module Planniq
  # Workflows (change workflows): the list, the canvas of the chosen workflow with the palette and the step settings,
  # its runs, and the Element and Nextcloud connectors. Administrators and workflow builders build workflows; the
  # connectors hold passwords, so they stay with administrators.
  class WorkflowsController < ::ApplicationController
    CONNECTORS = %w[element_url element_room element_token nextcloud_url nextcloud_user nextcloud_password].freeze
    SECRETS = %w[element_token nextcloud_password].freeze
    STEP_FIELDS = %w[value type approvers].freeze
    # What the step settings can set, by kind of step.
    SETTINGS = { "condition" => %w[field name value title text],
                 "approval" => %w[approvers inform within shows title text],
                 "action" => %w[field value type assignee due title_news days title text] }.freeze

    authorization_checked! :index, :create, :update, :destroy, :add_step, :update_step, :remove_step, :runs
    before_action :require_builder, except: :connectors
    before_action :require_admin, only: :connectors
    before_action :find_workflow, except: %i[index create connectors]
    menu_item :planniq_workflows
    helper ::Planniq::WorkflowsHelper
    helper ::Planniq::AgileHelper

    def index
      load_page
      render layout: "base"
    end

    def create
      workflow = Workflow.new(name: params[:name].to_s.strip, active: false, trigger: trigger_params, steps: [])
      if workflow.save
        redirect_to planniq_workflows_path(id: workflow.id)
      else
        flash[:error] = workflow.errors.full_messages.to_sentence
        redirect_to planniq_workflows_path
      end
    end

    def update
      attrs = {}
      attrs[:name] = params[:name].to_s.strip if params.key?(:name)
      attrs.merge!(active: params[:active] == "1", draft: false) if params.key?(:active)
      attrs.merge!(active: false, draft: true) if params.key?(:draft)
      attrs[:trigger] = trigger_params if params.key?(:event)
      flash[:error] = @workflow.errors.full_messages.to_sentence unless @workflow.update(attrs)
      redirect_to planniq_workflows_path(id: @workflow.id, step: params[:event] ? "trigger" : nil)
    end

    def destroy
      @workflow.destroy
      flash[:notice] = t("planniq.workflows.deleted", name: @workflow.name)
      redirect_to planniq_workflows_path
    end

    # Puts a step from the palette in at a + of the canvas.
    def add_step
      # The palette sends what to add as "condition:type", "approval" or "action:notify".
      kind, what = params[:step].to_s.split(":", 2)
      step = { "kind" => kind.to_s }
      step[kind == "condition" ? "field" : "action"] = what if what.present?
      STEP_FIELDS.each { |f| step[f] = params[f].to_s.strip if params[f].present? }
      step["approvers"] = step["approvers"].split(",").map(&:strip).compact_blank if step["approvers"]
      steps = OpenProject::Planniq::Flow.insert(@workflow.steps, path, step)
      flash[:error] = @workflow.errors.full_messages.to_sentence unless @workflow.update(steps:)
      redirect_to planniq_workflows_path(id: @workflow.id)
    end

    # The step settings: saves the fields of the chosen step.
    def update_step
      step = OpenProject::Planniq::Flow.at(@workflow.steps, path) or return redirect_to(planniq_workflows_path(id: @workflow.id))
      values = SETTINGS.fetch(step["kind"], []).select { |key| params.key?(key) }.to_h { |key| [key, params[key].to_s.strip] }
      values["approvers"] = values["approvers"].split(",").map(&:strip).compact_blank if values["approvers"]
      steps = OpenProject::Planniq::Flow.update(@workflow.steps, path, values)
      flash[:error] = @workflow.errors.full_messages.to_sentence unless @workflow.update(steps:)
      redirect_to planniq_workflows_path(id: @workflow.id, step: params[:path])
    end

    def remove_step
      @workflow.update(steps: OpenProject::Planniq::Flow.remove(@workflow.steps, path))
      redirect_to planniq_workflows_path(id: @workflow.id)
    end

    def runs
      @runs = OpenProject::Planniq::WorkflowsPage.runs(@workflow, limit: 200)
      render layout: "base"
    end

    # The connectors; a secret left empty keeps the one there is.
    def connectors
      settings = OpenProject::Planniq::Attributes.read
      CONNECTORS.each do |key|
        value = params[key].to_s.strip
        next if SECRETS.include?(key) && value.empty?

        settings[key] = value
      end
      Setting.plugin_openproject_planniq = settings
      flash[:notice] = t("planniq.workflows.connectors.saved")
      redirect_to planniq_workflows_path(id: params[:id])
    end

    private

    def require_builder
      deny_access unless OpenProject::Planniq::WorkflowsPage.builder?(User.current)
    end

    def load_page
      @workflows = Workflow.order(:id).to_a
      @workflow ||= @workflows.find { |w| w.id == params[:id].to_i } || @workflows.first
      @runs_count = OpenProject::Planniq::WorkflowsPage.runs_count
      @runs = @workflow ? OpenProject::Planniq::WorkflowsPage.runs(@workflow, limit: 5) : []
      @last_run = @workflow && OpenProject::Planniq::WorkflowsPage.last_run(@workflow)
      @settings = OpenProject::Planniq::Attributes.read
      @admin = User.current.admin?
      @step = chosen_step
      # A test run only reads, so it is a plain link.
      @test = OpenProject::Planniq::WorkflowsPage.test_run(@workflow) if @workflow && params[:test].present?
    end

    # The step whose settings show: the one asked for, else the first approval, else the trigger (as the board opens).
    def chosen_step
      return "trigger" unless @workflow

      asked = params[:step].to_s
      return "trigger" if asked == "trigger"

      parts = asked.split(".").map { |p| p.match?(/\A\d+\z/) ? p.to_i : p }
      return asked if asked.present? && OpenProject::Planniq::Flow.at(@workflow.steps, parts)

      first = @workflow.steps.index { |s| s["kind"] == "approval" }
      first ? first.to_s : "trigger"
    end

    def find_workflow
      @workflow = Workflow.find(params[:id])
    end

    def trigger_params
      kept = (@workflow&.trigger || {}).slice("in", "limit", "title", "text")
      fresh = { "in" => params[:in], "limit" => params[:limit], "title" => params[:trigger_title], "text" => params[:trigger_text] }.compact
      kept.merge(fresh.transform_values { |v| v.to_s.strip }).compact_blank
          .merge("event" => params[:event].to_s, "type" => params[:trigger_type].to_s.strip, "status" => params[:status].to_s.strip)
    end

    # A path as the canvas sends it: "1" or "1.approved.0".
    def path
      parts = params[:path].to_s.split(".")
      ok = parts.each_with_index.all? { |p, i| i.even? ? p.match?(/\A\d+\z/) : %w[approved rejected].include?(p) }
      ok && parts.length.odd? ? parts.map { |p| p.match?(/\A\d+\z/) ? p.to_i : p } : [0]
    end
  end
end
