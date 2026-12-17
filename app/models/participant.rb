class Participant < ApplicationRecord
  TOKEN_BYTES = 24 # 192 bits

  belongs_to :event
  has_one :assignment_as_giver, class_name: "Assignment", foreign_key: :giver_id, inverse_of: :giver, dependent: :restrict_with_exception
  has_one :assignment_as_receiver, class_name: "Assignment", foreign_key: :receiver_id, inverse_of: :receiver, dependent: :restrict_with_exception

  # The digest is used for lookups; the encrypted copy lets the admin re-copy links later.
  encrypts :invitation_token_secret

  before_validation :generate_invitation_token, on: :create
  before_validation :normalize_fields

  validates :name, presence: true, length: { maximum: 80 }
  validates :name, uniqueness: { scope: :event_id, case_sensitive: false, message: "is already on the list" }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 255 }, allow_blank: true
  validate :event_must_be_draft, on: [ :create, :update ]
  before_destroy :ensure_event_is_draft, prepend: true

  # Raw tokens are never queried directly; only their digest is.
  def self.digest_token(token)
    Digest::SHA256.hexdigest(token.to_s)
  end

  def self.find_by_invitation_token(token)
    return nil if token.blank? || token.length > 128

    find_by(invitation_token_digest: digest_token(token))
  end

  def invitation_token
    invitation_token_secret
  end

  def regenerate_invitation_token!
    generate_invitation_token(force: true)
    save!(validate: false)
  end

  def status
    if assignment_viewed_at then :viewed
    elsif opened_at then :opened
    else :pending
    end
  end

  def mark_opened!
    update_columns(opened_at: Time.current) if opened_at.nil?
  end

  def mark_viewed!
    now = Time.current
    update_columns(assignment_viewed_at: now, opened_at: opened_at || now)
  end

  # The participant this one has to give a gift to.
  def receiver
    assignment_as_giver&.receiver
  end

  private

  def generate_invitation_token(force: false)
    return if invitation_token_digest.present? && !force

    token = SecureRandom.urlsafe_base64(TOKEN_BYTES)
    self.invitation_token_secret = token
    self.invitation_token_digest = self.class.digest_token(token)
    self.invitation_token_created_at = Time.current
  end

  def normalize_fields
    self.name = name.to_s.squish
    self.email = email.to_s.strip.downcase.presence
  end

  def event_must_be_draft
    return if event.nil? || event.draft? || !(new_record? || name_changed? || email_changed?)

    errors.add(:base, "Participants can't be changed after assignments are generated. Reset the assignments first.")
  end

  def ensure_event_is_draft
    return if destroyed_by_association || event.draft?

    errors.add(:base, "Participants can't be removed after assignments are generated. Reset the assignments first.")
    throw :abort
  end
end
