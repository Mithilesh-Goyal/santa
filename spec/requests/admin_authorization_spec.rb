require "rails_helper"

# One admin must never be able to read or change another admin's events (IDOR).
RSpec.describe "Admin authorization" do
  let(:owner) { create(:user) }
  let(:intruder) { create(:user) }
  let!(:event) { create(:event, :assigned, user: owner, name: "Owner's secret event") }
  let(:participant) { event.participants.first }

  before { sign_in intruder }

  it "hides other admins' events from the dashboard" do
    get admin_root_path
    expect(response.body).not_to include("Owner&#39;s secret event")
  end

  it "answers 404 for every event page" do
    [
      admin_event_path(event), edit_admin_event_path(event),
      admin_event_assignments_path(event), new_admin_event_assignments_path(event),
      confirm_reset_admin_event_assignments_path(event),
      edit_admin_event_participant_path(event, participant)
    ].each do |path|
      get path
      expect(response).to have_http_status(:not_found), "expected #{path} to be 404"
      expect(response.body).not_to include(participant.name)
    end
  end

  it "does not leak the mapping in the 404 body" do
    get admin_event_assignments_path(event)
    event.assignments.includes(:giver, :receiver).each do |a|
      expect(response.body).not_to include(a.receiver.name)
    end
  end

  it "refuses writes" do
    patch admin_event_path(event), params: { event: { name: "Hijacked" } }
    expect(response).to have_http_status(:not_found)
    expect(event.reload.name).to eq("Owner's secret event")

    delete admin_event_path(event)
    expect(Event.exists?(event.id)).to be(true)

    delete admin_event_assignments_path(event), params: { confirmation: "RESET" }
    expect(event.reload).to be_assigned

    post regenerate_link_admin_event_participant_path(event, participant)
    expect(response).to have_http_status(:not_found)

    post admin_event_participants_path(event), params: { participant: { name: "Intruder" } }
    expect(event.participants.where(name: "Intruder")).to be_empty
  end

  it "does not let you reach a participant through your own event's URL" do
    mine = create(:event, user: intruder)
    get edit_admin_event_participant_path(mine, participant)
    expect(response).to have_http_status(:not_found)
  end
end
