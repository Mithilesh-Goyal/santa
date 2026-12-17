# Creator-facing pages for Sealed Santa. Nothing here can display who has whom: the assignments are
# never read outside SealedInvitationsController#reveal.
class SealedEventsController < ApplicationController
  before_action :authenticate_user!
  before_action :prevent_caching
  before_action :set_sealed_event, only: [ :show, :destroy ]
  before_action :require_mail_configured, only: [ :create ]

  def index
    @events = current_user.sealed_events.includes(:participants).order(created_at: :desc)
  end

  def new
    @event = current_user.sealed_events.build
    @rows = Array.new(3) { { name: "", email: "" } }
  end

  def create
    event = Sealed::EventCreator.call(user: current_user, name: event_name, participants: participant_rows)
    redirect_to sealed_event_path(event), notice: "Done! The names are drawn and every participant has been emailed their private link."
  rescue Sealed::EventCreator::Invalid => e
    @event = e.event
    render_form_again
  rescue Sealed::EventCreator::DeliveryFailed => e
    @event = current_user.sealed_events.build(name: event_name)
    flash.now[:alert] = "#{e.message} Nothing was saved or drawn, so you can fix the address and try again."
    render_form_again
  end

  def show
    @participants = @event.participants.to_a
  end

  def destroy
    @event.destroy!
    redirect_to sealed_events_path, notice: "\"#{@event.name}\" was deleted. Participants' links no longer work.", status: :see_other
  end

  private

  def set_sealed_event
    @event = current_user.sealed_events.find(params[:id])
  end

  def event_name
    params.expect(sealed_event: [ :name ])[:name]
  end

  def participant_rows
    params.permit(participants: [ :name, :email ]).fetch(:participants, []).map(&:to_h)
  end

  def render_form_again
    @rows = participant_rows.presence || Array.new(3) { { name: "", email: "" } }
    render :new, status: :unprocessable_entity
  end

  def require_mail_configured
    return if Rails.configuration.x.mail_configured

    @event = current_user.sealed_events.build(name: event_name)
    flash.now[:alert] = "Email delivery isn't set up on this server yet, so invitations can't be sent. See the README section \"Email\"."
    render_form_again
  end
end
