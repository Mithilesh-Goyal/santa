# The email contains only the personal link, never the name of the person being gifted.
class SealedMailer < ApplicationMailer
  def invitation(participant, token)
    @participant = participant
    @event = participant.sealed_event
    @url = sealed_invitation_url(token: token)

    mail to: participant.email, subject: "🎅 Your Secret Santa for #{@event.name}"
  end
end
