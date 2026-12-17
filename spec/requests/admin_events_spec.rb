require "rails_helper"

RSpec.describe "Admin events and participants" do
  let(:admin) { create(:user) }

  before { sign_in admin }

  describe "events" do
    it "lists only my events" do
      mine = create(:event, user: admin, name: "Mine")
      create(:event, name: "Theirs")
      get admin_root_path
      expect(response.body).to include("Mine")
      expect(response.body).not_to include("Theirs")
    end

    it "creates an event" do
      expect { post admin_events_path, params: { event: { name: "Friends 2026" } } }.to change { admin.events.count }.by(1)
      expect(response).to redirect_to(admin_event_path(admin.events.last))
    end

    it "re-renders with errors for invalid input" do
      post admin_events_path, params: { event: { name: "" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name can")
    end

    it "ignores attempts to mass-assign the owner" do
      other = create(:user)
      post admin_events_path, params: { event: { name: "X", user_id: other.id, status: "assigned" } }
      event = Event.order(:id).last
      expect(event.user).to eq(admin)
      expect(event).to be_draft
    end

    it "updates and deletes" do
      event = create(:event, user: admin)
      patch admin_event_path(event), params: { event: { name: "Renamed" } }
      expect(event.reload.name).to eq("Renamed")
      expect { delete admin_event_path(event) }.to change(Event, :count).by(-1)
    end

    it "deletes an event that already has assignments" do
      event = create(:event, :assigned, user: admin)
      expect { delete admin_event_path(event) }.to change(Event, :count).by(-1).and change(Assignment, :count).by(-4)
    end

    it "shows participants, status and copyable invitation links" do
      event = create(:event, :with_participants, user: admin, participant_count: 2)
      get admin_event_path(event)
      token = event.participants.first.invitation_token
      expect(response.body).to include("Person 1")
      expect(response.body).to include(invitation_url(token: token))
      expect(response.body).to include("Copy link")
    end
  end

  describe "participants" do
    let(:event) { create(:event, user: admin) }

    it "adds one participant" do
      post admin_event_participants_path(event), params: { participant: { name: "Rahul", email: "rahul@example.com" } }
      expect(event.participants.pluck(:name)).to eq([ "Rahul" ])
    end

    it "reports duplicates" do
      create(:participant, event: event, name: "Rahul")
      post admin_event_participants_path(event), params: { participant: { name: "rahul" } }
      follow_redirect!
      expect(response.body).to include("already on the list")
      expect(event.participants.count).to eq(1)
    end

    it "adds many at once" do
      post bulk_admin_event_participants_path(event), params: { names: "Rahul\nPriya\nAmit" }
      expect(event.participants.pluck(:name)).to match_array(%w[Rahul Priya Amit])
    end

    it "edits and removes before the draw" do
      participant = create(:participant, event: event, name: "Rahul")
      patch admin_event_participant_path(event, participant), params: { participant: { name: "Rahul S" } }
      expect(participant.reload.name).to eq("Rahul S")
      expect { delete admin_event_participant_path(event, participant) }.to change(Participant, :count).by(-1)
    end

    it "shows an error when editing with invalid data" do
      participant = create(:participant, event: event)
      patch admin_event_participant_path(event, participant), params: { participant: { name: "" } }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "locks participants after the draw" do
      assigned = create(:event, :assigned, user: admin)
      person = assigned.participants.first

      post admin_event_participants_path(assigned), params: { participant: { name: "Late" } }
      post bulk_admin_event_participants_path(assigned), params: { names: "Late2" }
      patch admin_event_participant_path(assigned, person), params: { participant: { name: "Renamed" } }
      delete admin_event_participant_path(assigned, person)

      expect(assigned.participants.reload.count).to eq(4)
      expect(person.reload.name).not_to eq("Renamed")
      expect(assigned.assignments.count).to eq(4)
    end

    it "issues a new invitation link and invalidates the old one" do
      participant = create(:participant, event: event)
      old = participant.invitation_token
      post regenerate_link_admin_event_participant_path(event, participant)
      expect(Participant.find_by_invitation_token(old)).to be_nil
      expect(event.audit_events.first.action).to eq("invitation_link_regenerated")
    end
  end
end
