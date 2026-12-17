require "rails_helper"

RSpec.describe "Sealed invitations (participant side)" do
  let!(:event) { create_sealed_event(name: "Office party") }
  let(:tokens) { emailed_tokens }
  let(:rahul) { event.participants.find_by!(email: "rahul@example.com") }
  let(:rahul_token) { tokens.fetch("rahul@example.com") }

  describe "invalid links" do
    it "answers 404 for unknown, id-based or digest-based tokens" do
      [ "wrong", rahul.id.to_s, rahul.token_digest, "a" * 200 ].each do |bad|
        get sealed_invitation_path(token: bad)
        expect(response).to have_http_status(:not_found)
        post reveal_sealed_invitation_path(token: bad)
        expect(response).to have_http_status(:not_found)
      end
    end

    it "does not accept the classic /invitations path or vice versa" do
      get invitation_path(token: rahul_token)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "opening the emailed link" do
    it "greets the participant and hides the result until the button is pressed" do
      get sealed_invitation_path(token: rahul_token)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Hello Rahul!").and include("Your Secret Santa assignment is ready.").and include("Reveal My Secret Santa")
      expect(response.body).not_to include("You have to give a gift to")
      expect(rahul.reload.opened_at).to be_present
      expect(rahul.viewed_at).to be_nil
    end

    it "shows no other participant name before the reveal" do
      get sealed_invitation_path(token: rahul_token)
      others = event.participants.where.not(id: rahul.id).pluck(:name)
      expect(others.select { |name| response.body.include?(name) }).to be_empty
    end
  end

  describe "revealing" do
    it "shows exactly the participant's own receiver and nothing else" do
      expected = rahul.receiver
      post reveal_sealed_invitation_path(token: rahul_token)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("You have to give a gift to").and include("#{expected.name}!")
      others = event.participants.where.not(id: [ rahul.id, expected.id ]).pluck(:name)
      expect(others.select { |name| response.body.include?(name) }).to be_empty
      expect(rahul.reload.viewed_at).to be_present
    end

    it "gives every participant their own, different result" do
      seen = tokens.map do |email, token|
        participant = event.participants.find_by!(email: email)
        post reveal_sealed_invitation_path(token: token)
        expect(response.body).to include("Hello #{participant.name}!").and include("#{participant.receiver.name}!")
        participant.receiver.name
      end
      expect(seen).to match_array(event.participants.map(&:name)) # everyone is received exactly once
    end

    it "shows the same result on every visit" do
      expected = rahul.receiver.name
      3.times do
        post reveal_sealed_invitation_path(token: rahul_token)
        expect(response.body).to include("#{expected}!")
      end
    end

    it "does not leak ids, digests, ciphertext or other people's tokens" do
      post reveal_sealed_invitation_path(token: rahul_token)
      other_tokens = tokens.except("rahul@example.com").values
      expect(other_tokens.select { |t| response.body.include?(t) }).to be_empty
      expect(response.body).not_to include(rahul.token_digest)
      expect(response.body).not_to include(rahul.receiver_mac)
      expect(response.body).not_to match(/sealed_receiver|receiver_id|giver_id/)
    end
  end

  describe "headers" do
    it "is private: no caching, no referrer, no indexing" do
      get sealed_invitation_path(token: rahul_token)
      expect(response.headers["Cache-Control"]).to include("no-store")
      expect(response.headers["Referrer-Policy"]).to eq("no-referrer")
      expect(response.headers["X-Robots-Tag"]).to include("noindex")
    end
  end

  describe "resent links" do
    it "invalidate the previous link" do
      old_token = rahul_token
      Sealed::InvitationResender.call(rahul)
      get sealed_invitation_path(token: old_token)
      expect(response).to have_http_status(:not_found)
      get sealed_invitation_path(token: token_from_email(ActionMailer::Base.deliveries.last))
      expect(response).to have_http_status(:ok)
    end
  end

  describe "logging" do
    it "redacts the token from request paths" do
      request = ActionDispatch::Request.new(Rack::MockRequest.env_for("/secret/#{rahul_token}/reveal"))
      expect(request.filtered_path).to eq("/secret/[FILTERED]/reveal")
      request = ActionDispatch::Request.new(Rack::MockRequest.env_for("/invitations/abc123"))
      expect(request.filtered_path).to eq("/invitations/[FILTERED]")
    end
  end

  describe "rate limiting" do
    around do |example|
      original = Rack::Attack.cache.store
      Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
      example.run
      Rack::Attack.cache.store = original
    end

    before { Rack::Attack.enabled = true }

    it "bans addresses that keep guessing sealed tokens" do
      10.times { |i| get sealed_invitation_path(token: "guess-#{i}") }
      get sealed_invitation_path(token: rahul_token)
      expect(response).to have_http_status(:too_many_requests)
    end

    it "throttles revealing" do
      21.times { post reveal_sealed_invitation_path(token: rahul_token) }
      expect(response).to have_http_status(:too_many_requests)
    end

    it "limits how many events one address can create per hour" do
      sign_in create(:user)
      7.times { |i| post sealed_events_path, params: { sealed_event: { name: "E#{i}" }, participants: [ { name: "A#{i}", email: "a#{i}@example.com" }, { name: "B#{i}", email: "b#{i}@example.com" } ] } }
      expect(response).to have_http_status(:too_many_requests)
      expect(SealedEvent.count).to be <= 7
    end
  end
end
