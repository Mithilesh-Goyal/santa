module Sealed
  # Creates a sealed event, draws the names and emails every participant their private link, all
  # or nothing: if any email can't be sent the whole thing is rolled back and nothing is saved.
  class EventCreator
    class Invalid < StandardError
      attr_reader :event

      def initialize(event)
        @event = event
        super(event.errors.full_messages.to_sentence)
      end
    end

    class DeliveryFailed < StandardError
      attr_reader :email

      def initialize(email, cause)
        @email = email
        super("Could not send the email to #{email} (#{cause.class}: #{cause.message.to_s.truncate(120)}).")
      end
    end

    def self.call(user:, name:, participants:, random: SecureRandom)
      new(user: user, name: name, participants: participants, random: random).call
    end

    def initialize(user:, name:, participants:, random: SecureRandom)
      @user = user
      @name = name
      @rows = Array(participants).map { |row| row.to_h.symbolize_keys.slice(:name, :email) }
        .reject { |row| row.values.all?(&:blank?) }
      @random = random
    end

    def call
      event = @user.sealed_events.build(name: @name, drawn_at: Time.current)
      @rows.each { |row| event.participants.build(name: row[:name], email: row[:email]) }
      raise Invalid, event unless event.valid?

      SealedEvent.transaction do
        begin
          event.save!
        rescue ActiveRecord::RecordInvalid
          raise Invalid, event
        end
        deliver_all(event, draw(event))
      end

      event
    end

    private

    # Returns { participant => raw_token }; the raw tokens exist only in memory and in the emails.
    def draw(event)
      people = event.participants.to_a
      by_id = people.index_by(&:id)
      pairs = Draw::Derangement.pairs(people.map(&:id), random: @random)
      verify!(pairs, by_id.keys)

      pairs.to_h do |giver_id, receiver_id|
        giver = by_id.fetch(giver_id)
        token = SealedParticipant.new_token
        giver.seal_receiver!(by_id.fetch(receiver_id))
        giver.update!(token_digest: SealedParticipant.digest_token(token))
        [ giver, token ]
      end
    end

    def deliver_all(event, tokens)
      tokens.each do |participant, token|
        begin
          SealedMailer.invitation(participant, token).deliver_now
        rescue StandardError => e
          raise DeliveryFailed.new(participant.email, e)
        end
        participant.update!(invitation_sent_at: Time.current)
      end
    end

    # Never persist a draw that breaks the rules.
    def verify!(pairs, ids)
      valid = pairs.map(&:first).sort == ids.sort && pairs.map(&:last).sort == ids.sort && pairs.none? { |g, r| g == r }
      raise Draw::GenerationFailed, "generated assignments failed validation" unless valid
    end
  end
end
