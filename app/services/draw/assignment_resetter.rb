module Draw
  # Deletes all assignments and returns the event to draft. Invitation links stay the same, but
  # opened/viewed tracking is cleared because the old results no longer apply.
  class AssignmentResetter
    def self.call(event, user:)
      Event.transaction do
        event.lock!
        raise NotGenerated, "Assignments have not been generated yet." unless event.assigned?

        count = event.assignments.delete_all
        event.participants.update_all(opened_at: nil, assignment_viewed_at: nil)
        event.update!(status: :draft, assignments_generated_at: nil)
        event.record("assignments_reset", user: user, assignments_removed: count)
      end

      event
    end
  end
end
