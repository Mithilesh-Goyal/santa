module Admin
  class AssignmentsController < BaseController
    before_action :set_event

    # Confirmation page before generating.
    def new
      return redirect_to(admin_event_path(@event), alert: "Assignments were already generated.") if @event.assigned?

      @participants = @event.participants
    end

    def create
      Draw::AssignmentGenerator.call(@event, user: current_user)
      redirect_to admin_event_assignments_path(@event), notice: "Assignments generated! Share the invitation links with your participants."
    rescue Draw::Error => e
      redirect_to admin_event_path(@event), alert: e.message
    end

    # The complete mapping. Only reachable by the event's own admin.
    def show
      return redirect_to(admin_event_path(@event), alert: "Generate the assignments first.") unless @event.assigned?

      @rows = @event.assignments.includes(:giver, :receiver).sort_by { |a| a.giver.name.downcase }
    end

    def confirm_reset
      redirect_to(admin_event_path(@event), alert: "There are no assignments to reset.") unless @event.assigned?
    end

    def destroy
      unless params[:confirmation].to_s.strip.casecmp?("reset")
        return redirect_to(confirm_reset_admin_event_assignments_path(@event), alert: "Type RESET to confirm.")
      end

      Draw::AssignmentResetter.call(@event, user: current_user)
      redirect_to admin_event_path(@event), notice: "Assignments were reset. You can edit participants and generate again.", status: :see_other
    rescue Draw::Error => e
      redirect_to admin_event_path(@event), alert: e.message, status: :see_other
    end
  end
end
