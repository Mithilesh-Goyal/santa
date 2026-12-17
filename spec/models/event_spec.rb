require "rails_helper"

RSpec.describe Event do
  it "is valid with a name and an admin" do
    expect(build(:event)).to be_valid
  end

  it "requires a name" do
    expect(build(:event, name: "")).not_to be_valid
  end

  it "rejects overly long names" do
    expect(build(:event, name: "x" * 121)).not_to be_valid
  end

  it "starts as a draft" do
    expect(create(:event)).to be_draft
  end

  it "rejects an expiry date in the past on create" do
    expect(build(:event, expires_at: 1.day.ago)).not_to be_valid
  end

  it "parses expires_on to the end of that day" do
    event = build(:event, expires_on: 3.days.from_now.to_date.to_s)
    expect(event.expires_at).to be_within(1.second).of(3.days.from_now.to_date.end_of_day)
  end

  it "flags an unparseable expires_on" do
    event = build(:event, expires_on: "not a date")
    expect(event).not_to be_valid
    expect(event.errors[:expires_on]).to be_present
  end

  describe "#expired?" do
    it "is false without an expiry" do
      expect(build(:event)).not_to be_expired
    end

    it "is true once the expiry has passed" do
      event = create(:event)
      event.update_columns(expires_at: 1.hour.ago)
      expect(event).to be_expired
    end
  end

  describe "#can_generate?" do
    it "needs at least two participants" do
      event = create(:event)
      create(:participant, event: event)
      expect(event.reload.can_generate?).to be(false)
      create(:participant, event: event)
      expect(event.reload.can_generate?).to be(true)
    end

    it "is false once assigned" do
      expect(create(:event, :assigned).can_generate?).to be(false)
    end
  end

  it "removes participants, assignments and audit events when destroyed" do
    event = create(:event, :assigned)
    expect { event.destroy! }.to change(Participant, :count).by(-4).and change(Assignment, :count).by(-4).and change(AuditEvent, :count).by(-1)
  end

  it "rejects an unknown status at the database level" do
    event = create(:event)
    expect { event.update_column(:status, 7) }.to raise_error(ActiveRecord::StatementInvalid)
  end
end
