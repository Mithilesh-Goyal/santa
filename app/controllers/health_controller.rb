# Deeper health check than /up: also verifies the database connection.
class HealthController < ActionController::Base
  def show
    ActiveRecord::Base.connection.execute("SELECT 1")
    render json: { status: "ok" }
  rescue StandardError
    render json: { status: "error" }, status: :service_unavailable
  end
end
