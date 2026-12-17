module Admin
  class EventsController < BaseController
    before_action :set_event, only: [ :show, :edit, :update, :destroy ]

    def index
      @events = current_user.events.includes(:participants).order(created_at: :desc)
    end

    def show
      @participants = @event.participants.to_a
      @audit_events = @event.audit_events.includes(:user).limit(20)
    end

    def new
      @event = current_user.events.build
    end

    def create
      @event = current_user.events.build(event_params)
      if @event.save
        redirect_to admin_event_path(@event), notice: "Event created. Now add your participants."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @event.update(event_params)
        redirect_to admin_event_path(@event), notice: "Event updated."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @event.destroy!
      redirect_to admin_root_path, notice: "Event \"#{@event.name}\" was deleted.", status: :see_other
    end

    private

    def event_params
      params.expect(event: [ :name, :expires_on ])
    end
  end
end
