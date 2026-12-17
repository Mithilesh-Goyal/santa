class Assignment < ApplicationRecord
  belongs_to :event
  belongs_to :giver, class_name: "Participant", inverse_of: :assignment_as_giver
  belongs_to :receiver, class_name: "Participant", inverse_of: :assignment_as_receiver

  validates :giver_id, uniqueness: { scope: :event_id }
  validates :receiver_id, uniqueness: { scope: :event_id }
  validate :giver_is_not_receiver
  validate :participants_belong_to_event

  # Assignments are immutable once generated; changing them requires a reset.
  attr_readonly :event_id, :giver_id, :receiver_id

  private

  def giver_is_not_receiver
    errors.add(:receiver, "can't be the same person as the giver") if giver_id.present? && giver_id == receiver_id
  end

  def participants_belong_to_event
    return if event_id.nil?

    errors.add(:giver, "must belong to the event") if giver && giver.event_id != event_id
    errors.add(:receiver, "must belong to the event") if receiver && receiver.event_id != event_id
  end
end
