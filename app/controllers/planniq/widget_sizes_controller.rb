# frozen_string_literal: true

module Planniq
  # Keeps the size a person dragged a widget to; only ever their own.
  class WidgetSizesController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :update

    def update
      page = params[:page].to_s
      return head(:unprocessable_entity) if page.empty? || page.length > OpenProject::Planniq::WidgetSizes::PAGE_LENGTH

      size = params[:size].respond_to?(:permit) ? params[:size].permit(:span, :width, :height).to_h : {}
      WidgetSize.remember!(User.current, page, params[:key].to_s, size)
      head :no_content
    end
  end
end
