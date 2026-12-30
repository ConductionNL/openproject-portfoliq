# frozen_string_literal: true

module Planniq
  # Reports (change reports): tabs per kind, a searchable switcher of shared and personal dashboards, a dashboard as a
  # grid of report widgets, and making, filling and arranging one's own dashboards.
  class ReportsController < ::ApplicationController
    before_action :require_login
    before_action :find_dashboard, only: %i[star layout add destroy share save]
    no_authorization_required! :star, :index, :create, :layout, :add, :destroy, :save_as, :share, :save
    menu_item :planniq_reports
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper
    helper ::Planniq::HomeHelper
    helper ::Planniq::MoneyHelper

    def index
      @list = OpenProject::Planniq::ReportsPage.list(User.current, query: params[:q])
      @dashboard = OpenProject::Planniq::ReportsPage.pick(@list, params[:dashboard])
      @tab = OpenProject::Planniq::Reports.tab(params[:tab], @dashboard&.layout || [])
      @data = @dashboard ? OpenProject::Planniq::ReportsPage.data(@dashboard, User.current) : {}
      @insights = OpenProject::Planniq::ReportsPage.insights(User.current)
      ids = @dashboard ? OpenProject::Planniq::ReportsPage.scope_ids(@dashboard, User.current) : ::Project.visible(User.current).active.ids
      @overview = OpenProject::Planniq::ReportsOverview.load(@tab, ::Project.visible(User.current).where(id: ids).ids, User.current)
      render layout: "base"
    end

    def create
      project = params[:project_id].present? ? ::Project.visible.find_by(id: params[:project_id]) : nil
      shared = params[:shared] == "1" && (User.current.admin? || (project && User.current.allowed_in_project?(:edit_project, project)))
      record = Dashboard.new(name: params[:name].to_s.strip, user: User.current, project:, shared:,
                             layout: OpenProject::Planniq::Reports.normalise(Array(params[:keys]).map { |k| { "key" => k } }))
      if record.save
        redirect_to planniq_reports_path(dashboard: record.id)
      else
        flash[:error] = record.errors.full_messages.to_sentence
        redirect_to planniq_reports_path
      end
    end

    def layout
      reports = OpenProject::Planniq::Reports
      # A tab shows part of the dashboard: what is on the other tabs stays.
      others = reports.normalise(@record.layout).reject { |w| reports::WIDGETS[w["key"]][0] == params[:tab] }
      @record.update!(layout: reports.normalise(params.permit(layout: %i[key size title]).to_h.fetch("layout", []) + others))
      head :no_content
    end

    def add
      layout = OpenProject::Planniq::Reports.normalise(@record.layout)
      fresh = Array(params[:keys]).map(&:to_s).reject { |k| layout.any? { |w| w["key"] == k } }
      @record.update!(layout: OpenProject::Planniq::Reports.normalise(fresh.map { |k| { "key" => k } } + layout))
      redirect_to planniq_reports_path(dashboard: @record.id)
    end

    # Save as: a dashboard of one's own, with the reports of the one on screen.
    def save_as
      source = Dashboard.visible_to(User.current).find(params[:id])
      copy = Dashboard.new(name: params[:name].to_s.strip, user: User.current, project: source.project, shared: false, layout: source.layout)
      flash[:error] = copy.errors.full_messages.to_sentence unless copy.save
      redirect_to planniq_reports_path(dashboard: copy.persisted? ? copy.id : source.id)
    end

    # The star: a person's own favourites, which come first in the list and open first.
    def star
      stars = OpenProject::Planniq::Preferences.read(User.current, :planniq_starred)
      stars = stars.include?(@record.id) ? stars - [@record.id] : stars + [@record.id]
      OpenProject::Planniq::Preferences.write(User.current, :planniq_starred, stars)
      redirect_to planniq_reports_path(dashboard: @record.id)
    end

    # Share: everyone who sees the project, or everyone, sees it; again and it is one's own.
    # Save keeps the dashboard as it is: its layout is saved on every change, so this says so and marks the moment.
    def save
      @record.touch
      flash[:notice] = t("planniq.reports.saved")
      redirect_to planniq_reports_path(dashboard: @record.id, tab: params[:tab])
    end

    def share
      @record.update!(shared: !@record.shared)
      redirect_to planniq_reports_path(dashboard: @record.id)
    end

    def destroy
      @record.destroy
      redirect_to planniq_reports_path
    end

    private

    def find_dashboard
      @record = Dashboard.visible_to(User.current).find(params[:id])
      deny_access unless @record.editable_by?(User.current)
    end
  end
end
