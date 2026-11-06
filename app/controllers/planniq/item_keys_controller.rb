# frozen_string_literal: true

module Planniq
  # A work item's key for the full view, and the address /items/G-1.
  class ItemKeysController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :show, :open

    def show
      wp = ::WorkPackage.visible.find(params[:id])
      render json: { key: OpenProject::Planniq::ItemKeys.of(wp) }
    end

    def open
      wp = OpenProject::Planniq::ItemKeys.find(params[:key])
      return render_404 unless wp

      redirect_to work_package_path(wp)
    end
  end
end
