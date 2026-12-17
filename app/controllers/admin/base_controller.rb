module Admin
  class BaseController < ApplicationController
    layout "application"

    before_action :authenticate_user!
    before_action :require_admin!
    before_action :prevent_caching

    private

    def require_admin!
      render_forbidden unless current_user.admin?
    end

    # Every event lookup is scoped to the signed-in admin, so another admin's
    # event id simply does not exist for them (404, not 403: no information leak).
    def set_event
      @event = current_user.events.find(params[:event_id] || params[:id])
    end
  end
end
