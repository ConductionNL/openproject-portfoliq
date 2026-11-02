# frozen_string_literal: true

module Planniq
  # What a Forgejo pipeline calls (change delivery), with the delivery token as its bearer: report a deploy, ask
  # whether a production deploy may go on (the openproject/approval step polls this), and report test results.
  class PipelineController < ::ApplicationController
    skip_before_action :verify_authenticity_token
    skip_before_action :check_if_login_required
    no_authorization_required! :create_deploy, :show_deploy, :create_results
    before_action :check_pipeline_token

    def create_deploy
      project = ::Project.find_by!(identifier: params[:project].to_s)
      deploy = OpenProject::Planniq::DeliveryPages.report_deploy!(project, version: params[:version].to_s, environment: params[:environment].to_s,
                                                                           run_url: params[:run_url].presence)
      render json: { id: deploy.id, state: deploy.state, decision: deploy.work_package_id }, status: :created
    end

    def show_deploy
      deploy = Planniq::Deploy.find(params[:id])
      render json: { id: deploy.id, answer: OpenProject::Planniq::DeliveryPages.answer!(deploy) }
    end

    def create_results
      project = ::Project.find_by!(identifier: params[:project].to_s)
      results = params.permit(results: %i[suite title state note])[:results].to_a.map(&:to_h)
      run = OpenProject::Planniq::DeliveryPages.report_results!(project, name: params[:name].to_s.presence || "Pipeline", results:)
      render json: { id: run.id, bugs: run.results.filter_map(&:bug_id) }, status: :created
    end

    private

    def check_pipeline_token
      expected = OpenProject::Planniq::Attributes.read["delivery_token"].to_s
      given = request.authorization.to_s.delete_prefix("Bearer ")
      head :unauthorized unless expected.present? && ActiveSupport::SecurityUtils.secure_compare(expected, given)
    end
  end
end
