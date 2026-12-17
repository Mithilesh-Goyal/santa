class SealedParticipantsController < ApplicationController
  before_action :authenticate_user!
  before_action :prevent_caching

  # Sends a participant a fresh private link by email. The link is never shown to the creator.
  def resend
    event = current_user.sealed_events.find(params[:sealed_event_id])
    participant = event.participants.find(params[:id])
    Sealed::InvitationResender.call(participant)
    redirect_to sealed_event_path(event), notice: "A new link was emailed to #{participant.name}. The old link no longer works.", status: :see_other
  rescue Sealed::EventCreator::DeliveryFailed => e
    redirect_to sealed_event_path(event), alert: "#{e.message} Their previous link still works.", status: :see_other
  end
end
