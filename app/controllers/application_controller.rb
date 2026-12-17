class ApplicationController < ActionController::Base
  rescue_from ActiveRecord::RecordNotFound, with: :render_not_found

  protected

  def after_sign_in_path_for(_resource)
    admin_root_path
  end

  def after_sign_out_path_for(_scope)
    root_path
  end

  def render_not_found
    render "errors/not_found", status: :not_found, formats: :html
  end

  def render_forbidden
    render "errors/forbidden", status: :forbidden, formats: :html
  end

  # Pages that contain secrets (tokens, assignments) must never be stored by browsers or proxies.
  def prevent_caching
    response.headers["Cache-Control"] = "no-store, no-cache, must-revalidate, private"
    response.headers["Pragma"] = "no-cache"
    response.headers["X-Robots-Tag"] = "noindex, nofollow"
  end
end
