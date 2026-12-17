# A "sealed" Secret Santa: the draw happens when the event is created, every participant gets a
# private emailed link, and nobody (including the creator) can list who has whom.
class SealedEvent < ApplicationRecord
  MIN_PARTICIPANTS = 2
  MAX_PARTICIPANTS = 30

  belongs_to :user
  has_many :participants, -> { order(:name) }, class_name: "SealedParticipant", dependent: :destroy, inverse_of: :sealed_event

  validates :name, presence: true, length: { maximum: 120 }
  validate :participant_count_in_range, on: :create
  validate :no_duplicate_participants, on: :create

  private

  # Rows submitted together are still unsaved, so database uniqueness checks can't see them.
  def no_duplicate_participants
    { name: "name", email: "email" }.each_key do |field|
      values = participants.map { |p| p.public_send(field).to_s.squish.downcase }.reject(&:blank?)
      duplicates = values.tally.select { |_, count| count > 1 }.keys
      errors.add(:base, "Each #{field} can only be used once (repeated: #{duplicates.join(', ')}).") if duplicates.any?
    end
  end

  def participant_count_in_range
    count = participants.size
    if count < MIN_PARTICIPANTS
      errors.add(:base, "Add at least #{MIN_PARTICIPANTS} participants.")
    elsif count > MAX_PARTICIPANTS
      errors.add(:base, "A sealed event can have at most #{MAX_PARTICIPANTS} participants.")
    end
  end
end
