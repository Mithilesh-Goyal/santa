require "rails_helper"

RSpec.describe Sealed::EventCreator do
  let(:user) { create(:user) }

  def decrypted_pairs(event)
    event.participants.reload.map { |p| [ p, p.receiver ] }
  end

  it "draws a valid secret santa: nobody gets themselves, everyone gives and receives exactly once" do
    event = create_sealed_event(user: user)
    pairs = decrypted_pairs(event)

    expect(pairs.map { |g, _| g.id }).to match_array(event.participants.map(&:id))
    expect(pairs.map { |_, r| r.id }).to match_array(event.participants.map(&:id))
    expect(pairs.none? { |g, r| g == r }).to be(true)
  end

  it "draws validly for many events and sizes" do
    [ 2, 3, 7, 30 ].each do |size|
      people = Array.new(size) { |i| { name: "Person #{i}", email: "person#{i}@example.com" } }
      event = create_sealed_event(user: user, name: "Size #{size}", people: people)
      pairs = decrypted_pairs(event)
      expect(pairs.map { |_, r| r.id }).to match_array(event.participants.map(&:id))
      expect(pairs.none? { |g, r| g == r }).to be(true)
    end
  end

  it "emails every participant exactly once, to their own address" do
    create_sealed_event(user: user)
    mails = ActionMailer::Base.deliveries
    expect(mails.map { |m| m.to.first }).to match_array(SealedHelpers::PEOPLE.map { |p| p[:email] })
    expect(mails.size).to eq(5)
  end

  it "sends a unique link in each email and only its digest is stored" do
    event = create_sealed_event(user: user)
    tokens = emailed_tokens
    expect(tokens.values.uniq.size).to eq(5)
    expect(tokens.values).to all(satisfy { |t| t.length >= 30 })
    event.participants.each do |participant|
      expect(participant.token_digest).to eq(SealedParticipant.digest_token(tokens[participant.email]))
    end
  end

  it "never puts anyone's assignment in an email" do
    event = create_sealed_event(user: user)
    event.participants.each do |giver|
      mail = ActionMailer::Base.deliveries.find { |m| m.to.first == giver.email }
      body = mail.body.encoded
      others = event.participants.where.not(id: giver.id).pluck(:name)
      expect(others.select { |name| body.include?(name) }).to be_empty
      expect(mail.subject).not_to include(giver.receiver.name)
      expect(body).to include("/secret/")
    end
  end

  it "records when the link was emailed" do
    event = create_sealed_event(user: user)
    expect(event.participants.map(&:invitation_sent_at)).to all(be_present)
  end

  it "ignores blank rows" do
    event = create_sealed_event(user: user, people: SealedHelpers::PEOPLE + [ { name: "", email: "" }, { name: " ", email: "" } ])
    expect(event.participants.count).to eq(5)
  end

  describe "validation failures" do
    it "refuses fewer than two participants and sends nothing" do
      expect { create_sealed_event(user: user, people: SealedHelpers::PEOPLE.first(1)) }.to raise_error(described_class::Invalid)
      expect(SealedEvent.count).to eq(0)
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "refuses duplicate emails" do
      people = SealedHelpers::PEOPLE.first(3) + [ { name: "Other", email: "RAHUL@example.com" } ]
      expect { create_sealed_event(user: user, people: people) }.to raise_error(described_class::Invalid)
      expect(SealedParticipant.count).to eq(0)
    end

    it "refuses a missing event name" do
      expect { create_sealed_event(user: user, name: "") }.to raise_error(described_class::Invalid)
    end
  end

  describe "when an email can't be sent" do
    it "saves nothing at all (no event, no participants, no draw)" do
      calls = 0
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now) do
        calls += 1
        raise Net::SMTPFatalError, "550 mailbox unavailable" if calls == 3
      end

      expect { create_sealed_event(user: user) }.to raise_error(described_class::DeliveryFailed, /Could not send the email to/)
      expect(SealedEvent.count).to eq(0)
      expect(SealedParticipant.count).to eq(0)
    end

    it "names the failing address" do
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError, "bad")
      expect { create_sealed_event(user: user) }.to raise_error(described_class::DeliveryFailed) { |e| expect(e.email).to match(/@example.com/) }
    end
  end

  it "never persists an invalid draw" do
    allow(Draw::Derangement).to receive(:pairs) { |ids, **| ids.map { |id| [ id, id ] } }
    expect { create_sealed_event(user: user) }.to raise_error(Draw::GenerationFailed)
    expect(SealedEvent.count).to eq(0)
  end
end

RSpec.describe Sealed::InvitationResender do
  let!(:event) { create_sealed_event }
  let!(:old_token) { emailed_tokens.fetch("priya@example.com") }
  let(:participant) { event.participants.find_by!(email: "priya@example.com") }

  before { ActionMailer::Base.deliveries.clear }

  it "emails a new link and kills the old one, keeping the same draw" do
    receiver_before = participant.receiver
    described_class.call(participant)

    mail = ActionMailer::Base.deliveries.last
    new_token = token_from_email(mail)
    expect(mail.to).to eq([ "priya@example.com" ])
    expect(new_token).not_to eq(old_token)
    expect(SealedParticipant.find_by_token(new_token)).to eq(participant)
    expect(SealedParticipant.find_by_token(old_token)).to be_nil
    expect(participant.reload.receiver).to eq(receiver_before)
  end

  it "keeps the old link working when the email fails" do
    allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError, "nope")
    expect { described_class.call(participant) }.to raise_error(Sealed::EventCreator::DeliveryFailed)
    expect(SealedParticipant.find_by_token(old_token)).to eq(participant)
  end
end
