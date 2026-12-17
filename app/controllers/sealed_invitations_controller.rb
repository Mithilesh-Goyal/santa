# Public, token-based page. A participant can only ever reach their own record, and only their own
# result is ever decrypted here.
class SealedInvitationsController < ApplicationController
  BAN_LIMIT = InvitationsController::BAN_LIMIT

  before_action :prevent_caching
  before_action :harden_headers
  before_action :load_participant

  def show
    @participant.mark_opened!
  end

  def reveal
    @receiver = @participant.receiver
    return render_not_found unless @receiver

    @participant.mark_viewed!
    render :show
  end

  private

  def harden_headers
    response.headers["Referrer-Policy"] = "no-referrer"
  end

  def load_participant
    @participant = SealedParticipant.includes(:sealed_event).find_by_token(params[:token])

    if @participant
      @event = @participant.sealed_event
    else
      Rack::Attack::Fail2Ban.filter("invalid-token:#{request.ip}", **BAN_LIMIT) { true } if Rack::Attack.enabled
      render_not_found
    end
  end
end
