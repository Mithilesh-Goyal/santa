require "rails_helper"

RSpec.describe SealedEvent do
  let(:user) { create(:user) }

  def build_event(count, name: "Santa")
    event = user.sealed_events.build(name: name, drawn_at: Time.current)
    count.times { |i| event.participants.build(name: "P#{i}", email: "p#{i}@example.com") }
    event
  end

  it "is valid with a name and enough participants" do
    expect(build_event(3)).to be_valid
  end

  it "needs a name" do
    expect(build_event(3, name: "")).not_to be_valid
  end

  it "needs at least two participants" do
    event = build_event(1)
    expect(event).not_to be_valid
    expect(event.errors[:base].join).to include("at least 2")
  end

  it "caps the number of participants" do
    expect(build_event(SealedEvent::MAX_PARTICIPANTS + 1)).not_to be_valid
  end

  it "is removed with its participants" do
    event = create_sealed_event(user: user)
    expect { event.destroy! }.to change(SealedParticipant, :count).by(-5)
  end
end
