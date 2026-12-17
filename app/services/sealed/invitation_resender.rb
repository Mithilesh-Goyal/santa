module Sealed
  # Issues a fresh link for one participant (the old link stops working) and emails it.
  # The new link is never shown in the app. If sending fails, the old link stays valid.
  class InvitationResender
    def self.call(participant)
      token = SealedParticipant.new_token

      SealedParticipant.transaction do
        participant.update!(token_digest: SealedParticipant.digest_token(token), opened_at: nil, viewed_at: nil)
        begin
          SealedMailer.invitation(participant, token).deliver_now
        rescue StandardError => e
          raise EventCreator::DeliveryFailed.new(participant.email, e)
        end
        participant.update!(invitation_sent_at: Time.current)
      end

      participant
    end
  end
end
