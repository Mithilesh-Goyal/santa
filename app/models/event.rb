class Event < ApplicationRecord
  MIN_PARTICIPANTS = 2

  belongs_to :user
  # Assignments reference participants, so they must be removed first.
  has_many :assignments, dependent: :delete_all
  has_many :participants, -> { order(:name) }, dependent: :destroy
  has_many :audit_events, -> { order(created_at: :desc) }, dependent: :delete_all

  enum :status, { draft: 0, assigned: 1 }, default: :draft

  validates :name, presence: true, length: { maximum: 120 }
  validate :expiry_in_future, on: :create
  validate :expiry_parsed

  # Form-friendly date; the link expires at the end of that day.
  def expires_on
    expires_at&.to_date
  end

  def expires_on=(value)
    self.expires_at = value.present? ? Date.parse(value.to_s).end_of_day : nil
  rescue Date::Error
    self.expires_at = nil
    @invalid_expiry = true
  end

  def expired?
    expires_at.present? && expires_at < Time.current
  end

  def can_generate?
    draft? && participants.size >= MIN_PARTICIPANTS
  end

  def record(action, user:, **metadata)
    audit_events.create!(action: action, user: user, metadata: metadata)
  end

  private

  def expiry_parsed
    errors.add(:expires_on, "is not a valid date") if @invalid_expiry
  end

  def expiry_in_future
    errors.add(:expires_at, "must be in the future") if expires_at.present? && expires_at <= Time.current
  end
end
