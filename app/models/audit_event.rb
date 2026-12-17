class AuditEvent < ApplicationRecord
  belongs_to :event
  belongs_to :user, optional: true

  validates :action, presence: true

  # Audit rows are append-only; they are only removed together with their event.
  def readonly?
    !new_record?
  end
end
