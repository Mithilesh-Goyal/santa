require "rails_helper"

RSpec.describe SealedParticipant do
  let!(:event) { create_sealed_event }
  let(:participant) { event.participants.find_by!(email: "rahul@example.com") }

  it "normalises names and emails" do
    record = event.participants.build(name: "  Sam   Lee ", email: " SAM@Example.COM ")
    record.valid?
    expect(record.name).to eq("Sam Lee")
    expect(record.email).to eq("sam@example.com")
  end

  it "requires a valid email" do
    expect(event.participants.build(name: "X", email: "")).not_to be_valid
    expect(event.participants.build(name: "X", email: "not-an-email")).not_to be_valid
  end

  it "rejects duplicate names and emails in the same event, ignoring case" do
    expect(event.participants.build(name: "rahul", email: "new@example.com")).not_to be_valid
    expect(event.participants.build(name: "New", email: "RAHUL@example.com")).not_to be_valid
  end

  it "backs the uniqueness rules with database indexes" do
    dup = SealedParticipant.new(sealed_event: event, name: "RAHUL", email: "other@example.com", token_digest: "x")
    expect { dup.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "enforces at database level that nobody is received twice" do
    first, second = event.participants.to_a.first(2)
    mac = described_class.receiver_mac(event.id, 12_345)
    first.update_columns(receiver_mac: mac)
    expect { second.update_columns(receiver_mac: mac) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "finds participants by token digest only" do
    token = emailed_tokens["rahul@example.com"]
    expect(described_class.find_by_token(token)).to eq(participant)
    expect(described_class.find_by_token(participant.token_digest)).to be_nil
    expect(described_class.find_by_token(participant.id.to_s)).to be_nil
    expect(described_class.find_by_token(nil)).to be_nil
    expect(described_class.find_by_token("a" * 500)).to be_nil
  end

  describe "secrecy" do
    it "never serialises secrets" do
      json = participant.to_json
      expect(json).not_to include("sealed_receiver", "receiver_mac", "token_digest")
      expect(participant.as_json.keys).not_to include("sealed_receiver")
    end

    it "keeps the receiver out of #inspect" do
      expect(participant.inspect).not_to include(participant.sealed_receiver.to_s) if participant.sealed_receiver.to_s.length > 3
      expect(participant.inspect).to include("[FILTERED]")
    end

    it "stores the receiver encrypted, not as a plain id" do
      raw = ActiveRecord::Base.connection.select_value("SELECT sealed_receiver FROM sealed_participants WHERE id = #{participant.id}")
      expect(raw).not_to eq(participant.receiver.id.to_s)
      expect(raw).to include("\"p\"") # Active Record encryption payload
    end

    it "does not store the raw token anywhere" do
      token = emailed_tokens["rahul@example.com"]
      row = ActiveRecord::Base.connection.select_one("SELECT * FROM sealed_participants WHERE id = #{participant.id}")
      expect(row.values.map(&:to_s).join(" ")).not_to include(token)
    end
  end
end
