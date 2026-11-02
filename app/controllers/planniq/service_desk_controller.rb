# frozen_string_literal: true

module Planniq
  # The service desk and its request portal (change service-desk). Every signed-in person files requests in the
  # portal and sees their own; the desk with its queues is for administrators and members of the Service desk project.
  class ServiceDeskController < ::ApplicationController
    before_action :require_login
    before_action :require_agent, except: %i[portal file]
    before_action :find_request, only: %i[assign link intake]
    no_authorization_required! :index, :assign, :link, :intake, :portal, :file
    menu_item :planniq_service_desk
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper

    def index
      @queue = OpenProject::Planniq::Desk::QUEUES.include?(params[:queue].to_s) ? params[:queue].to_s : "open"
      @filters = { kind: params[:kind].presence, priority: params[:priority].presence, sla: params[:sla].presence }.compact
      @desk = OpenProject::Planniq::DeskPage.load(User.current, queue: @queue, filters: @filters)
      render layout: "base"
    end

    def assign
      @request.work_package.update_columns(assigned_to_id: User.current.id, updated_at: Time.current)
      redirect_back_or_to planniq_service_desk_path
    end

    # Links the request to the work item that solves it, by its number.
    def link
      solver = ::WorkPackage.visible.find_by(id: params[:work_package_id].to_s.delete("#").to_i)
      if solver
        OpenProject::Planniq::DeskPage.link!(@request, solver)
        flash[:notice] = t("planniq.desk.linked", id: solver.id)
      else
        flash[:error] = t("planniq.desk.no_work_item")
      end
      redirect_back_or_to planniq_service_desk_path
    end

    def intake
      request = OpenProject::Planniq::DeskPage.to_intake!(@request, User.current)
      flash[:notice] = t("planniq.desk.to_intake_done", subject: request.subject)
      redirect_back_or_to planniq_service_desk_path
    end

    def portal
      @mine = OpenProject::Planniq::DeskPage.mine(User.current)
      render layout: "base"
    end

    def file
      if params[:subject].to_s.strip.empty?
        flash[:error] = t("planniq.desk.portal.subject_missing")
      else
        r = OpenProject::Planniq::DeskPage.file!(User.current, kind: params[:kind].to_s, subject: params[:subject].to_s.strip,
                                                               description: params[:description].to_s, priority: params[:priority].to_s)
        flash[:notice] = t("planniq.desk.portal.filed", id: "SD-#{r.work_package_id}")
      end
      redirect_to planniq_portal_path
    end

    private

    def require_agent
      deny_access unless OpenProject::Planniq::DeskPage.agent?(User.current)
    end

    def find_request
      @request = DeskRequest.find(params[:id])
    end
  end
end
