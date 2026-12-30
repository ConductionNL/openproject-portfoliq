# frozen_string_literal: true

module Planniq
  # A work item's key for the full view, and the address /items/G-1.
  class ItemKeysController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :show, :open, :lookup

    def show
      wp = ::WorkPackage.visible.find(params[:id])
      render json: { key: OpenProject::Planniq::ItemKeys.of(wp) }
    end

    # What the top bar's search shows for a key.
    def lookup
      key = params[:q].to_s.strip.upcase
      wp = OpenProject::Planniq::ItemKeys.key?(key) ? OpenProject::Planniq::ItemKeys.find(key) : nil
      return render(json: {}) unless wp

      render json: { key: OpenProject::Planniq::ItemKeys.of(wp), subject: wp.subject, project: wp.project&.name, url: work_package_path(wp) }
    end

    def open
      wp = OpenProject::Planniq::ItemKeys.find(params[:key])
      return render_404 unless wp

      redirect_to work_package_path(wp)
    end
  end
end
