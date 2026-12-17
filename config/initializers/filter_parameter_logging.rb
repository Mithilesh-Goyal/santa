# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc
]

# Invitation tokens live in the URL path (/invitations/<token>), which Rails would otherwise log
# verbatim in "Started GET ...". Redact them so logs never contain working links.
module RedactInvitationTokenInLogs
  def filtered_path
    super.sub(%r{\A(/(?:invitations|secret)/)[^/?]+}, '\1[FILTERED]')
  end
end
ActiveSupport.on_load(:action_controller_base) { ActionDispatch::Request.prepend(RedactInvitationTokenInLogs) }
