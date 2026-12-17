require "rails_helper"

RSpec.describe "Sealed events (creator side)" do
  let(:admin) { create(:user) }
  let(:rows) { SealedHelpers::PEOPLE.map { |p| { name: p[:name], email: p[:email] } } }
  let(:params) { { sealed_event: { name: "Office Santa" }, participants: rows } }

  describe "access control" do
    let!(:event) { create_sealed_event(user: admin) }

    it "requires login for every sealed page" do
      [ sealed_events_path, new_sealed_event_path, sealed_event_path(event) ].each do |path|
        get path
        expect(response).to redirect_to(new_user_session_path), "expected #{path} to require login"
      end
      post sealed_events_path, params: params
      expect(response).to redirect_to(new_user_session_path)
      delete sealed_event_path(event)
      expect(response).to redirect_to(new_user_session_path)
      post resend_sealed_event_participant_path(event, event.participants.first)
      expect(response).to redirect_to(new_user_session_path)
      expect(SealedEvent.count).to eq(1)
    end

    it "hides one user's sealed events from another (404, no existence leak)" do
      sign_in create(:user)
      get sealed_event_path(event)
      expect(response).to have_http_status(:not_found)
      delete sealed_event_path(event)
      expect(response).to have_http_status(:not_found)
      post resend_sealed_event_participant_path(event, event.participants.first)
      expect(response).to have_http_status(:not_found)
      get sealed_events_path
      expect(response.body).not_to include("Family Santa")
      expect(SealedEvent.exists?(event.id)).to be(true)
    end

    it "doesn't let you reach a participant through another event's URL" do
      mine = create_sealed_event(user: admin, name: "Mine", people: [ { name: "A", email: "a@example.com" }, { name: "B", email: "b@example.com" } ])
      post resend_sealed_event_participant_path(mine, event.participants.first)
      expect(response).to redirect_to(new_user_session_path)
      sign_in admin
      post resend_sealed_event_participant_path(mine, event.participants.first)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "creating" do
    before { sign_in admin }

    it "renders the form" do
      get new_sealed_event_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Draw names &amp; send emails")
      expect(response.body.scan('name="participants[][email]"').size).to eq(4) # 3 rows + the JS template
    end

    it "draws, emails everyone and redirects to the event page" do
      expect { post sealed_events_path, params: params }.to change(SealedEvent, :count).by(1)
      event = SealedEvent.last
      expect(response).to redirect_to(sealed_event_path(event))
      expect(event.user).to eq(admin)
      expect(ActionMailer::Base.deliveries.size).to eq(5)
    end

    it "shows validation errors and keeps what was typed, sending nothing" do
      post sealed_events_path, params: { sealed_event: { name: "" }, participants: [ { name: "Solo", email: "solo@example.com" } ] }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name can").and include("at least 2")
      expect(response.body).to include("solo@example.com")
      expect(SealedEvent.count).to eq(0)
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "reports an email that can't be sent and saves nothing" do
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError, "550 no such user")
      post sealed_events_path, params: params
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Could not send the email to").and include("Nothing was saved or drawn")
      expect(SealedEvent.count).to eq(0)
      expect(SealedParticipant.count).to eq(0)
    end

    it "refuses to run when email isn't configured" do
      allow(Rails.configuration.x).to receive(:mail_configured).and_return(false)
      post sealed_events_path, params: params
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Email delivery isn&#39;t set up")
      expect(SealedEvent.count).to eq(0)
    end

    it "ignores attempts to mass-assign the owner or the draw" do
      other = create(:user)
      post sealed_events_path, params: params.deep_merge(sealed_event: { user_id: other.id }, participants: [ { name: "X", email: "x@example.com", sealed_receiver: "1", token_digest: "abc" } ] + rows)
      event = SealedEvent.last
      expect(event.user).to eq(admin)
      expect(event.participants.map(&:token_digest)).not_to include("abc")
    end
  end

  describe "the creator can never see who got whom" do
    before { sign_in admin }

    let!(:event) { create_sealed_event(user: admin) }

    it "shows participants and delivery status but no assignment, link or ciphertext" do
      get sealed_event_path(event)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sealed").and include("can't show who got whom")

      tokens = emailed_tokens.values
      expect(tokens.select { |t| response.body.include?(t) }).to be_empty
      expect(response.body).not_to include("/secret/")
      event.participants.each do |p|
        expect(response.body).not_to include(p.token_digest)
        expect(response.body).not_to include(p.receiver_mac)
        expect(response.body).not_to include(p.read_attribute_before_type_cast(:sealed_receiver).to_s)
      end
    end

    it "has no route that lists assignments" do
      %w[assignments assignment mapping results].each do |segment|
        get "/sealed/#{event.id}/#{segment}"
        expect(response).to have_http_status(:not_found)
      end
    end

    it "does not leak assignments through the dashboard, JSON or other formats" do
      get sealed_events_path
      expect(response.body).not_to include("/secret/")
      get sealed_event_path(event, format: :json)
      expect(response).not_to have_http_status(:ok)
    end

    it "is never cached" do
      get sealed_event_path(event)
      expect(response.headers["Cache-Control"]).to include("no-store")
    end
  end

  describe "resend" do
    before { sign_in admin }

    let!(:event) { create_sealed_event(user: admin) }
    let(:priya) { event.participants.find_by!(email: "priya@example.com") }

    it "emails a fresh link and never displays it" do
      old = emailed_tokens.fetch("priya@example.com")
      ActionMailer::Base.deliveries.clear

      post resend_sealed_event_participant_path(event, priya)
      follow_redirect!

      new_token = token_from_email(ActionMailer::Base.deliveries.last)
      expect(response.body).to include("A new link was emailed to Priya")
      expect(response.body).not_to include(new_token)
      expect(SealedParticipant.find_by_token(old)).to be_nil
      expect(SealedParticipant.find_by_token(new_token)).to eq(priya)
    end

    it "keeps the old link when sending fails" do
      old = emailed_tokens.fetch("priya@example.com")
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError, "x")
      post resend_sealed_event_participant_path(event, priya)
      follow_redirect!
      expect(response.body).to include("Their previous link still works")
      expect(SealedParticipant.find_by_token(old)).to eq(priya)
    end
  end

  it "deletes an event and kills the links" do
    sign_in admin
    event = create_sealed_event(user: admin)
    token = emailed_tokens.values.first
    delete sealed_event_path(event)
    expect(SealedEvent.exists?(event.id)).to be(false)
    get sealed_invitation_path(token: token)
    expect(response).to have_http_status(:not_found)
  end
end
