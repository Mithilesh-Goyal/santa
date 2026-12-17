module Draw
  # Generates all assignments for an event in one transaction.
  #
  # The event row is locked for the duration so two admins (or a double click) can't generate
  # twice; the unique indexes on assignments are the final safety net.
  class AssignmentGenerator
    def self.call(event, user:, random: SecureRandom)
      new(event, user: user, random: random).call
    end

    def initialize(event, user:, random: SecureRandom)
      @event = event
      @user = user
      @random = random
    end

    def call
      Event.transaction do
        @event.lock!

        raise AlreadyGenerated, "Assignments were already generated for this event." unless @event.draft?

        participants = @event.participants.reload.to_a
        if participants.size < Event::MIN_PARTICIPANTS
          raise NotEnoughParticipants, "At least #{Event::MIN_PARTICIPANTS} participants are needed."
        end

        pairs = Derangement.pairs(participants.map(&:id), random: @random)
        verify!(pairs, participants.map(&:id))

        now = Time.current
        Assignment.insert_all!(
          pairs.map { |giver_id, receiver_id| { event_id: @event.id, giver_id: giver_id, receiver_id: receiver_id, created_at: now, updated_at: now } }
        )

        @event.update!(status: :assigned, assignments_generated_at: now)
        @event.record("assignments_generated", user: @user, participant_count: participants.size)
      end

      @event
    end

    private

    # Defence in depth: never persist a mapping that breaks the rules.
    def verify!(pairs, ids)
      givers = pairs.map(&:first)
      receivers = pairs.map(&:last)
      valid = givers.sort == ids.sort && receivers.sort == ids.sort && pairs.none? { |g, r| g == r }
      raise GenerationFailed, "generated assignments failed validation" unless valid
    end
  end
end
