require "rails_helper"

RSpec.describe Draw::AssignmentGenerator do
  let(:admin) { create(:user) }

  def generate(event) = described_class.call(event, user: admin)

  def assert_valid_draw(event)
    assignments = event.assignments.reload
    ids = event.participants.reload.map(&:id)
    expect(assignments.size).to eq(ids.size)
    expect(assignments.map(&:giver_id)).to match_array(ids)
    expect(assignments.map(&:receiver_id)).to match_array(ids)
    expect(assignments.none? { |a| a.giver_id == a.receiver_id }).to be(true)
  end

  it "gives every participant exactly one other person, with no duplicates" do
    event = create(:event, :with_participants, participant_count: 8, user: admin)
    generate(event)
    assert_valid_draw(event)
  end

  it "marks the event assigned, stamps the time and writes an audit entry" do
    event = create(:event, :with_participants, user: admin)
    generate(event)
    expect(event.reload).to be_assigned
    expect(event.assignments_generated_at).to be_present
    expect(event.audit_events.first).to have_attributes(action: "assignments_generated", user: admin)
  end

  it "works for exactly two participants" do
    event = create(:event, :with_participants, participant_count: 2, user: admin)
    generate(event)
    assert_valid_draw(event)
  end

  it "works for a large list" do
    event = create(:event, user: admin)
    rows = 300.times.map { |i| { event_id: event.id, name: "P#{i}", invitation_token_digest: "d#{i}", invitation_token_created_at: Time.current, created_at: Time.current, updated_at: Time.current } }
    Participant.insert_all!(rows)
    generate(event)
    assert_valid_draw(event)
  end

  it "refuses fewer than two participants and saves nothing" do
    event = create(:event, :with_participants, participant_count: 1, user: admin)
    expect { generate(event) }.to raise_error(Draw::NotEnoughParticipants)
    expect(Assignment.count).to eq(0)
    expect(event.reload).to be_draft
  end

  it "refuses to generate twice and leaves the first draw untouched" do
    event = create(:event, :with_participants, user: admin)
    generate(event)
    before = event.assignments.order(:giver_id).pluck(:giver_id, :receiver_id)
    expect { generate(event) }.to raise_error(Draw::AlreadyGenerated)
    expect(event.assignments.order(:giver_id).pluck(:giver_id, :receiver_id)).to eq(before)
  end

  it "refuses when another process already generated (stale in-memory event)" do
    event = create(:event, :with_participants, user: admin)
    stale = Event.find(event.id)
    generate(event)
    expect { generate(stale) }.to raise_error(Draw::AlreadyGenerated)
    expect(Assignment.where(event_id: event.id).count).to eq(4)
  end

  it "rolls back everything when saving fails midway" do
    event = create(:event, :with_participants, user: admin)
    allow(Assignment).to receive(:insert_all!).and_wrap_original do |original, rows|
      original.call(rows)
      raise ActiveRecord::StatementInvalid, "boom"
    end

    expect { generate(event) }.to raise_error(ActiveRecord::StatementInvalid)
    expect(Assignment.count).to eq(0)
    expect(event.reload).to be_draft
    expect(event.assignments_generated_at).to be_nil
    expect(event.audit_events).to be_empty
  end

  it "rolls back when the derangement can't be produced" do
    event = create(:event, :with_participants, user: admin)
    allow(Draw::Derangement).to receive(:pairs).and_raise(Draw::GenerationFailed)
    expect { generate(event) }.to raise_error(Draw::GenerationFailed)
    expect(Assignment.count).to eq(0)
    expect(event.reload).to be_draft
  end

  it "never persists a mapping that fails verification" do
    event = create(:event, :with_participants, user: admin)
    ids = event.participants.map(&:id)
    allow(Draw::Derangement).to receive(:pairs).and_return(ids.map { |id| [ id, id ] })
    expect { generate(event) }.to raise_error(Draw::GenerationFailed)
    expect(Assignment.count).to eq(0)
  end
end
