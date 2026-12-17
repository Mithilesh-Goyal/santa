require "rails_helper"

RSpec.describe Participant do
  let(:event) { create(:event) }

  it "is valid with a name" do
    expect(build(:participant, event: event)).to be_valid
  end

  it "requires a name" do
    expect(build(:participant, event: event, name: " ")).not_to be_valid
  end

  it "squishes whitespace in names" do
    expect(create(:participant, event: event, name: "  Rahul   Sharma ").name).to eq("Rahul Sharma")
  end

  it "rejects duplicate names in the same event, ignoring case" do
    create(:participant, event: event, name: "Priya")
    duplicate = build(:participant, event: event, name: "priya")
    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:name]).to include("is already on the list")
  end

  it "enforces name uniqueness in the database too" do
    create(:participant, event: event, name: "Priya")
    duplicate = build(:participant, event: event, name: "PRIYA")
    duplicate.valid? # runs the token/normalisation callbacks; the uniqueness error is expected here
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "allows the same name in different events" do
    create(:participant, event: event, name: "Priya")
    expect(build(:participant, event: create(:event), name: "Priya")).to be_valid
  end

  it "validates the optional email format" do
    expect(build(:participant, event: event, email: "nope")).not_to be_valid
    expect(build(:participant, event: event, email: "A@Example.com").tap(&:valid?).email).to eq("a@example.com")
    expect(build(:participant, event: event, email: "")).to be_valid
  end

  describe "invitation tokens" do
    let(:participant) { create(:participant, event: event) }

    it "generates a long random token and stores only its digest for lookup" do
      expect(participant.invitation_token.length).to be >= 30
      expect(participant.invitation_token_digest).to eq(Digest::SHA256.hexdigest(participant.invitation_token))
      expect(participant.invitation_token_digest).not_to include(participant.invitation_token)
    end

    it "does not store the raw token in plain text" do
      raw = ActiveRecord::Base.connection.select_value("SELECT invitation_token_secret FROM participants WHERE id = #{participant.id}")
      expect(raw).not_to include(participant.invitation_token)
    end

    it "gives every participant a different token" do
      tokens = create_list(:participant, 5, event: event).map(&:invitation_token)
      expect(tokens.uniq.size).to eq(5)
    end

    it "finds a participant by token" do
      expect(described_class.find_by_invitation_token(participant.invitation_token)).to eq(participant)
    end

    it "returns nil for blank, unknown or oversized tokens" do
      expect(described_class.find_by_invitation_token(nil)).to be_nil
      expect(described_class.find_by_invitation_token("")).to be_nil
      expect(described_class.find_by_invitation_token("nope")).to be_nil
      expect(described_class.find_by_invitation_token("a" * 500)).to be_nil
    end

    it "does not find a participant by the digest itself" do
      expect(described_class.find_by_invitation_token(participant.invitation_token_digest)).to be_nil
    end

    it "invalidates the old link when regenerated" do
      old = participant.invitation_token
      participant.regenerate_invitation_token!
      expect(described_class.find_by_invitation_token(old)).to be_nil
      expect(described_class.find_by_invitation_token(participant.invitation_token)).to eq(participant)
    end
  end

  describe "#status" do
    let(:participant) { create(:participant, event: event) }

    it "moves from pending to opened to viewed" do
      expect(participant.status).to eq(:pending)
      participant.mark_opened!
      expect(participant.status).to eq(:opened)
      participant.mark_viewed!
      expect(participant.status).to eq(:viewed)
    end

    it "keeps the first opened time" do
      participant.mark_opened!
      first = participant.opened_at
      participant.mark_opened!
      expect(participant.opened_at).to eq(first)
    end
  end

  describe "after assignments are generated" do
    let(:event) { create(:event, :assigned) }
    let(:participant) { event.participants.first }

    it "can't be added to the event" do
      expect(build(:participant, event: event)).not_to be_valid
    end

    it "can't be renamed" do
      expect(participant.update(name: "Someone else")).to be(false)
    end

    it "can't be removed" do
      expect(participant.destroy).to be(false)
      expect(participant.errors[:base]).to be_present
      expect(described_class.exists?(participant.id)).to be(true)
    end

    it "can still receive a new invitation link" do
      expect { participant.regenerate_invitation_token! }.not_to raise_error
    end
  end
end
