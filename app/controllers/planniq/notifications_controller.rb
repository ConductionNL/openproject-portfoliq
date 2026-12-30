# frozen_string_literal: true

module Planniq
  # Marks one of a person's own notifications as read.
  class NotificationsController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :read

    def read
      ::Notification.where(recipient: User.current).find(params[:id]).update(read_ian: true)
      redirect_back fallback_location: notifications_path
    end
  end
end
