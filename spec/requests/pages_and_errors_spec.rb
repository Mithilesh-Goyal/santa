require "rails_helper"

RSpec.describe "Public pages" do
  # Behave like production: route errors go through ErrorsController instead of the debug page.
  around do |example|
    config = Rails.application.env_config
    original = config.slice("action_dispatch.show_exceptions", "action_dispatch.show_detailed_exceptions")
    config["action_dispatch.show_exceptions"] = :all
    config["action_dispatch.show_detailed_exceptions"] = false
    example.run
    config.merge!(original)
  end

  it "renders the home page" do
    get root_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Secret Santa")
  end

  it "answers health checks" do
    get "/up"
    expect(response).to have_http_status(:ok)
    get "/health"
    expect(response.parsed_body).to eq("status" => "ok")
  end

  it "renders friendly error pages with the right status" do
    { 403 => "Access denied", 404 => "find that", 410 => "has ended", 429 => "Slow down", 500 => "Something went wrong" }.each do |code, text|
      get "/#{code}"
      expect(response).to have_http_status(code)
      expect(response.body).to include(text)
    end
  end

  it "renders the not-found page for unknown routes" do
    get "/definitely/not/here"
    expect(response).to have_http_status(:not_found)
    expect(response.body).to include("find that")
  end

  it "sets a Content-Security-Policy without unsafe-inline" do
    get root_path
    csp = response.headers["Content-Security-Policy"]
    expect(csp).to include("default-src 'none'")
    expect(csp).not_to include("unsafe-inline")
  end
end
