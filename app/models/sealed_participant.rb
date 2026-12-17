class SealedParticipant < ApplicationRecord
  TOKEN_BYTES = 24 # 192 bits

  belongs_to :sealed_event, inverse_of: :participants

  # The receiver's id, encrypted at rest. Encrypted attributes are also hidden from #inspect.
  encrypts :sealed_receiver

  before_validation :normalize_fields
  # Placeholder nobody holds: unusable until the draw issues the real emailed link.
  before_validation(on: :create) { self.token_digest ||= self.class.digest_token(SecureRandom.hex(32)) }

  validates :name, presence: true, length: { maximum: 80 }
  validates :name, uniqueness: { scope: :sealed_event_id, case_sensitive: false, message: "appears twice" }
  validates :email, presence: true, length: { maximum: 255 }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :email, uniqueness: { scope: :sealed_event_id, case_sensitive: false, message: "appears twice" }

  def self.digest_token(token)
    Digest::SHA256.hexdigest(token.to_s)
  end

  def self.find_by_token(token)
    return nil if token.blank? || token.length > 128

    find_by(token_digest: digest_token(token))
  end

  # Keyed hash so the database can enforce "everyone is received exactly once" without holding
  # the receiver's id in a readable form.
  def self.receiver_mac(event_id, receiver_id)
    key = Rails.application.key_generator.generate_key("sealed-santa/receiver-mac", 32)
    OpenSSL::HMAC.hexdigest("SHA256", key, "#{event_id}:#{receiver_id}")
  end

  def self.new_token
    SecureRandom.urlsafe_base64(TOKEN_BYTES)
  end

  def seal_receiver!(receiver)
    update!(sealed_receiver: receiver.id.to_s, receiver_mac: self.class.receiver_mac(sealed_event_id, receiver.id))
  end

  # Only the participant's own reveal page may call this.
  def receiver
    SealedParticipant.find_by(id: sealed_receiver, sealed_event_id: sealed_event_id) if sealed_receiver.present?
  end

  def mark_opened!
    update_columns(opened_at: Time.current) if opened_at.nil?
  end

  def mark_viewed!
    now = Time.current
    update_columns(viewed_at: now, opened_at: opened_at || now)
  end

  # Defence in depth: even if a participant is ever serialized to JSON, secrets stay out.
  def serializable_hash(options = nil)
    super.except("sealed_receiver", "receiver_mac", "token_digest")
  end

  private

  def normalize_fields
    self.name = name.to_s.squish
    self.email = email.to_s.strip.downcase.presence
  end
end
