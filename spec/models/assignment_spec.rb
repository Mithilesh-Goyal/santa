require "rails_helper"

RSpec.describe Assignment do
  let(:event) { create(:event, :with_participants, participant_count: 3) }
  let(:a) { event.participants[0] }
  let(:b) { event.participants[1] }
  let(:c) { event.participants[2] }

  it "is valid for two different participants of the event" do
    expect(described_class.new(event: event, giver: a, receiver: b)).to be_valid
  end

  it "rejects self-assignment in the model" do
    assignment = described_class.new(event: event, giver: a, receiver: a)
    expect(assignment).not_to be_valid
    expect(assignment.errors[:receiver]).to be_present
  end

  it "rejects self-assignment in the database" do
    expect { described_class.new(event: event, giver: a, receiver: a).save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid, /no_self_assignment/)
  end

  it "rejects a giver who already gives" do
    described_class.create!(event: event, giver: a, receiver: b)
    duplicate = described_class.new(event: event, giver: a, receiver: c)
    expect(duplicate).not_to be_valid
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "rejects a receiver who is already taken" do
    described_class.create!(event: event, giver: a, receiver: c)
    duplicate = described_class.new(event: event, giver: b, receiver: c)
    expect(duplicate).not_to be_valid
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "rejects participants from another event in the model and in the database" do
    outsider = create(:participant)
    assignment = described_class.new(event: event, giver: a, receiver: outsider)
    expect(assignment).not_to be_valid
    expect { assignment.save!(validate: false) }.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it "can't be changed once saved" do
    assignment = described_class.create!(event: event, giver: a, receiver: b)
    expect { assignment.update!(receiver_id: c.id) }.to raise_error(ActiveRecord::ReadonlyAttributeError)
    expect(assignment.reload.receiver).to eq(b)
  end
end
