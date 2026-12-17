require "rails_helper"

RSpec.describe Draw::AssignmentResetter do
  let(:event) { create(:event, :assigned) }

  it "removes assignments, returns the event to draft and records the reset" do
    event.participants.first.mark_viewed!
    described_class.call(event, user: event.user)

    expect(event.reload).to be_draft
    expect(event.assignments).to be_empty
    expect(event.assignments_generated_at).to be_nil
    expect(event.participants.map(&:status).uniq).to eq([ :pending ])
    expect(event.audit_events.first).to have_attributes(action: "assignments_reset")
  end

  it "keeps invitation links stable" do
    tokens = event.participants.map(&:invitation_token)
    described_class.call(event, user: event.user)
    expect(event.participants.reload.map(&:invitation_token)).to match_array(tokens)
  end

  it "allows editing and drawing again" do
    described_class.call(event, user: event.user)
    create(:participant, event: event.reload, name: "Newcomer")
    Draw::AssignmentGenerator.call(event, user: event.user)
    expect(event.assignments.count).to eq(5)
  end

  it "refuses when nothing was generated" do
    draft = create(:event)
    expect { described_class.call(draft, user: draft.user) }.to raise_error(Draw::NotGenerated)
  end
end
