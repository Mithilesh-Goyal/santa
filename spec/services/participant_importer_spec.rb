require "rails_helper"

RSpec.describe Draw::ParticipantImporter do
  let(:event) { create(:event) }

  it "adds names separated by newlines, commas and semicolons" do
    result = described_class.call(event, "Rahul\nPriya, Amit;Neha\r\n\n  ")
    expect(result.created.map(&:name)).to eq(%w[Rahul Priya Amit Neha])
    expect(event.participants.count).to eq(4)
  end

  it "skips duplicates (also case-insensitive) and reports them" do
    create(:participant, event: event, name: "Rahul")
    result = described_class.call(event, "rahul\nPriya\nPriya")
    expect(result.created.map(&:name)).to eq([ "Priya" ])
    expect(result.skipped.size).to eq(2)
  end

  it "handles blank input" do
    result = described_class.call(event, "  \n ")
    expect(result.created).to be_empty
    expect(result.skipped).to be_empty
  end
end
