require "rails_helper"

RSpec.describe "Participant invitations" do
  let(:event) { create(:event, :with_participants, participant_count: 5, name: "Office party") }
  let(:rahul) { event.participants.find_by!(name: "Person 1") }

  def draw!
    Draw::AssignmentGenerator.call(event, user: event.user)
  end

  describe "invalid tokens" do
    it "shows a not-found page" do
      get invitation_path(token: "totally-wrong")
      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("find that")
    end

    it "does not accept a participant id or token digest in place of a token" do
      get invitation_path(token: rahul.id.to_s)
      expect(response).to have_http_status(:not_found)
      get invitation_path(token: rahul.invitation_token_digest)
      expect(response).to have_http_status(:not_found)
    end

    it "does not allow revealing with an invalid token" do
      draw!
      post reveal_invitation_path(token: "totally-wrong")
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "before the draw" do
    it "greets the participant and explains the draw hasn't happened" do
      get invitation_path(token: rahul.invitation_token)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Hello Person 1!")
      expect(response.body).to include("hasn't happened yet")
      expect(response.body).not_to include("Reveal My Secret Santa")
    end

    it "refuses to reveal anything" do
      post reveal_invitation_path(token: rahul.invitation_token)
      expect(response).to redirect_to(invitation_path(token: rahul.invitation_token))
      expect(rahul.reload.assignment_viewed_at).to be_nil
    end
  end

  describe "after the draw" do
    before { draw! }

    it "shows a hidden result with a reveal button" do
      get invitation_path(token: rahul.invitation_token)
      expect(response.body).to include("Hello Person 1!")
      expect(response.body).to include("Your Secret Santa assignment is ready.")
      expect(response.body).to include("Reveal My Secret Santa")
      expect(rahul.reload.status).to eq(:opened)
    end

    it "does not put any receiver's name in the page before the reveal" do
      get invitation_path(token: rahul.invitation_token)
      others = event.participants.where.not(id: rahul.id).pluck(:name)
      expect(others.select { |name| response.body.include?(name) }).to be_empty
    end

    it "reveals only the participant's own receiver" do
      expected = rahul.reload.receiver
      post reveal_invitation_path(token: rahul.invitation_token)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("You have to give a gift to")
      expect(response.body).to include(expected.name)

      unexpected = event.participants.where.not(id: [ rahul.id, expected.id ]).pluck(:name)
      expect(unexpected.select { |name| response.body.include?(name) }).to be_empty
      expect(rahul.reload.status).to eq(:viewed)
    end

    it "keeps showing the same result on later visits" do
      expected = rahul.receiver.name
      2.times do
        post reveal_invitation_path(token: rahul.invitation_token)
        expect(response.body).to include(expected)
      end
    end

    it "never exposes ids, digests or other tokens" do
      post reveal_invitation_path(token: rahul.invitation_token)
      other_tokens = event.participants.where.not(id: rahul.id).map(&:invitation_token)
      expect(response.body).not_to include(rahul.invitation_token_digest)
      expect(other_tokens.select { |t| response.body.include?(t) }).to be_empty
      expect(response.body).not_to match(/giver_id|receiver_id|"assignments"/)
    end

    it "gives each participant a different link and each sees only their own result" do
      event.participants.each do |participant|
        post reveal_invitation_path(token: participant.invitation_token)
        expect(response.body).to include(participant.receiver.name)
        expect(response.body).to include("Hello #{participant.name}!")
      end
    end

    it "can't be used to read other participants via the admin area" do
      get admin_event_assignments_path(event)
      expect(response).to redirect_to(new_user_session_path)
    end

    it "uses privacy-preserving headers" do
      get invitation_path(token: rahul.invitation_token)
      expect(response.headers["Cache-Control"]).to include("no-store")
      expect(response.headers["Referrer-Policy"]).to eq("no-referrer")
      expect(response.headers["X-Robots-Tag"]).to include("noindex")
    end

    it "stops working after a reset, and the old receiver is not shown" do
      Draw::AssignmentResetter.call(event, user: event.user)
      post reveal_invitation_path(token: rahul.invitation_token)
      expect(response).to redirect_to(invitation_path(token: rahul.invitation_token))
      expect(response.body).not_to include("You have to give a gift to")
    end

    it "does not reveal any receiver after the token was regenerated" do
      old = rahul.invitation_token
      rahul.regenerate_invitation_token!
      post reveal_invitation_path(token: old)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "expired events" do
    it "shows the expired page for the link and the reveal" do
      draw!
      event.update_columns(expires_at: 1.day.ago)
      get invitation_path(token: rahul.invitation_token)
      expect(response).to have_http_status(:gone)
      expect(response.body).to include("has ended")
      post reveal_invitation_path(token: rahul.invitation_token)
      expect(response).to have_http_status(:gone)
      expect(response.body).not_to include("You have to give a gift to")
    end
  end
end
