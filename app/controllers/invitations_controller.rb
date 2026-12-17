# Public, token-based participant access. A participant can only ever reach their own record.
class InvitationsController < ApplicationController
  BAN_LIMIT = { maxretry: 10, findtime: 10.minutes, bantime: 15.minutes }.freeze

  before_action :prevent_caching
  before_action :harden_headers
  before_action :load_participant
  before_action :ensure_event_active

  def show
    @participant.mark_opened! if @event.assigned?
  end

  def reveal
    return redirect_to(invitation_path(params[:token])) unless @event.assigned?

    @receiver = @participant.receiver
    return render_not_found unless @receiver

    @participant.mark_viewed!
    render :show
  end

  private

  # Links carry a secret, so keep them out of Referer headers and search indexes.
  def harden_headers
    response.headers["Referrer-Policy"] = "no-referrer"
  end

  def load_participant
    @participant = Participant.includes(:event).find_by_invitation_token(params[:token])

    if @participant
      @event = @participant.event
    else
      # Count misses per IP; repeated guessing gets the address banned for a while.
      Rack::Attack::Fail2Ban.filter("invalid-token:#{request.ip}", **BAN_LIMIT) { true } if Rack::Attack.enabled
      render_not_found
    end
  end

  def ensure_event_active
    render "errors/expired", status: :gone if @event.expired?
  end
end
