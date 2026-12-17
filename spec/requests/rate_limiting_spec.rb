require "rails_helper"

RSpec.describe "Rate limiting" do
  around do |example|
    original_store = Rack::Attack.cache.store
    Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
    example.run
    Rack::Attack.cache.store = original_store
  end

  before { Rack::Attack.enabled = true }

  it "throttles repeated login attempts" do
    11.times { post user_session_path, params: { user: { email: "x@example.com", password: "wrong-password" } } }
    expect(response).to have_http_status(:too_many_requests)
    expect(response.headers["Retry-After"]).to be_present
  end

  it "throttles revealing" do
    21.times { post reveal_invitation_path(token: "abc") }
    expect(response).to have_http_status(:too_many_requests)
  end

  it "bans addresses that keep guessing invitation tokens, even for valid links afterwards" do
    participant = create(:participant)
    10.times { |i| get invitation_path(token: "guess-#{i}") }
    get invitation_path(token: participant.invitation_token)
    expect(response).to have_http_status(:too_many_requests)
  end

  it "leaves normal use alone" do
    participant = create(:participant)
    5.times { get invitation_path(token: participant.invitation_token) }
    expect(response).to have_http_status(:ok)
  end
end
