require "rails_helper"

RSpec.describe "Admin assignments" do
  let(:admin) { create(:user) }
  let(:event) { create(:event, :with_participants, user: admin, participant_count: 5) }

  before { sign_in admin }

  describe "generate" do
    it "shows a confirmation page first" do
      get new_admin_event_assignments_path(event)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Yes, draw names")
      expect(event.assignments).to be_empty
    end

    it "creates a valid draw" do
      post admin_event_assignments_path(event)
      expect(response).to redirect_to(admin_event_assignments_path(event))
      expect(event.reload).to be_assigned
      expect(event.assignments.map(&:giver_id)).to match_array(event.participants.map(&:id))
      expect(event.assignments.none? { |a| a.giver_id == a.receiver_id }).to be(true)
    end

    it "refuses with fewer than two participants" do
      small = create(:event, :with_participants, user: admin, participant_count: 1)
      post admin_event_assignments_path(small)
      expect(response).to redirect_to(admin_event_path(small))
      follow_redirect!
      expect(response.body).to include("At least 2 participants")
      expect(small.assignments).to be_empty
    end

    it "does not regenerate an existing draw" do
      post admin_event_assignments_path(event)
      before = event.assignments.order(:giver_id).pluck(:giver_id, :receiver_id)
      post admin_event_assignments_path(event)
      expect(response).to redirect_to(admin_event_path(event))
      expect(event.assignments.order(:giver_id).pluck(:giver_id, :receiver_id)).to eq(before)
    end

    it "redirects the confirmation page once assigned" do
      post admin_event_assignments_path(event)
      get new_admin_event_assignments_path(event)
      expect(response).to redirect_to(admin_event_path(event))
    end
  end

  describe "results" do
    it "shows the complete mapping with statuses to the owner" do
      post admin_event_assignments_path(event)
      event.participants.first.mark_viewed!
      get admin_event_assignments_path(event)
      event.assignments.includes(:giver, :receiver).each do |a|
        expect(response.body).to include(a.giver.name).and include(a.receiver.name)
      end
      expect(response.body).to include("Viewed").and include("Pending")
    end

    it "sends admins back to the event before the draw" do
      get admin_event_assignments_path(event)
      expect(response).to redirect_to(admin_event_path(event))
    end

    it "is never cached" do
      post admin_event_assignments_path(event)
      get admin_event_assignments_path(event)
      expect(response.headers["Cache-Control"]).to include("no-store")
    end
  end

  describe "reset" do
    before { post admin_event_assignments_path(event) }

    it "needs the typed confirmation" do
      delete admin_event_assignments_path(event)
      expect(event.reload).to be_assigned
      delete admin_event_assignments_path(event), params: { confirmation: "nope" }
      expect(event.reload).to be_assigned
      expect(event.assignments.count).to eq(5)
    end

    it "clears the draw, allows editing again and keeps an audit trail" do
      delete admin_event_assignments_path(event), params: { confirmation: "reset" }
      expect(response).to redirect_to(admin_event_path(event))
      expect(event.reload).to be_draft
      expect(event.assignments).to be_empty
      expect(event.audit_events.map(&:action)).to include("assignments_generated", "assignments_reset")

      post admin_event_participants_path(event), params: { participant: { name: "Late joiner" } }
      expect(event.participants.count).to eq(6)
    end

    it "shows the confirmation page" do
      get confirm_reset_admin_event_assignments_path(event)
      expect(response.body).to include("Type RESET")
    end
  end
end
