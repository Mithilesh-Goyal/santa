module Admin
  class ParticipantsController < BaseController
    before_action :set_event
    before_action :set_participant, only: [ :edit, :update, :destroy, :regenerate_link ]
    before_action :require_draft, only: [ :create, :bulk, :update, :destroy, :edit ]

    def create
      participant = @event.participants.build(participant_params)
      if participant.save
        redirect_to admin_event_path(@event), notice: "#{participant.name} added."
      else
        redirect_to admin_event_path(@event), alert: participant.errors.full_messages.to_sentence
      end
    end

    def bulk
      result = Draw::ParticipantImporter.call(@event, params[:names])
      message = "#{result.created.size} participant(s) added."
      flash_type = result.created.any? ? :notice : :alert
      message += " Skipped: #{result.skipped.to_sentence}." if result.skipped.any?
      message = "Paste at least one name." if result.created.empty? && result.skipped.empty?
      redirect_to admin_event_path(@event), flash_type => message
    end

    def edit
    end

    def update
      if @participant.update(participant_params)
        redirect_to admin_event_path(@event), notice: "Participant updated."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @participant.destroy
        redirect_to admin_event_path(@event), notice: "#{@participant.name} removed.", status: :see_other
      else
        redirect_to admin_event_path(@event), alert: @participant.errors.full_messages.to_sentence, status: :see_other
      end
    end

    def regenerate_link
      @participant.regenerate_invitation_token!
      @event.record("invitation_link_regenerated", user: current_user, participant: @participant.name)
      redirect_to admin_event_path(@event), notice: "New link created for #{@participant.name}. The old link no longer works."
    end

    private

    def set_participant
      @participant = @event.participants.find(params[:id])
    end

    def participant_params
      params.expect(participant: [ :name, :email ])
    end

    def require_draft
      return if @event.draft?

      redirect_to admin_event_path(@event), alert: "Participants can't be changed after assignments are generated. Reset the assignments first."
    end
  end
end
