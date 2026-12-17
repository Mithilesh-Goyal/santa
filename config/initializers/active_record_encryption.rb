# NOTE: the "secret-santa/..." labels below are key-derivation contexts, not branding. Do not rename them:
# changing them would make already-stored invitation tokens undecryptable.
# Keys for `encrypts` (used for the recoverable copy of invitation tokens) are derived from
# SECRET_KEY_BASE so the app needs no extra secrets. Rotating SECRET_KEY_BASE makes previously
# stored copies unreadable; admins can then use "New link" to issue fresh links.
generator = Rails.application.key_generator

ActiveRecord::Encryption.configure(
  primary_key: generator.generate_key("secret-santa/active-record-encryption/primary", 32),
  deterministic_key: generator.generate_key("secret-santa/active-record-encryption/deterministic", 32),
  key_derivation_salt: generator.generate_key("secret-santa/active-record-encryption/salt", 32)
)
