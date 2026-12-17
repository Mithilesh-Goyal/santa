require "rails_helper"

# Real concurrency needs committed data and separate connections, so this spec opts out of
# transactional tests and cleans up after itself.
RSpec.describe Draw::AssignmentGenerator, "under concurrent requests" do
  self.use_transactional_tests = false

  after do
    Event.destroy_all
    User.destroy_all
  end

  it "lets exactly one of several simultaneous requests win" do
    admin = create(:user)
    event = create(:event, :with_participants, participant_count: 6, user: admin)
    outcomes = Queue.new

    threads = 4.times.map do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          described_class.call(Event.find(event.id), user: admin)
          outcomes << :generated
        rescue Draw::AlreadyGenerated
          outcomes << :already_generated
        end
      end
    end
    threads.each(&:join)

    results = Array.new(outcomes.size) { outcomes.pop }
    expect(results.tally).to eq(generated: 1, already_generated: 3)
    expect(event.assignments.count).to eq(6)
    expect(event.assignments.pluck(:receiver_id)).to match_array(event.participants.pluck(:id))
    expect(event.audit_events.count).to eq(1)
  end
end
