class ErrorsController < ApplicationController
  skip_forgery_protection
  layout "application"

  TEMPLATES = {
    "403" => "forbidden",
    "404" => "not_found",
    "410" => "expired",
    "422" => "unprocessable",
    "429" => "too_many_requests",
    "500" => "server_error"
  }.freeze

  def show
    code = params[:code].to_s
    render "errors/#{TEMPLATES.fetch(code, 'not_found')}", status: TEMPLATES.key?(code) ? code.to_i : 404, formats: :html
  end
end
