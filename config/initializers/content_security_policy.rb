# Strict CSP: no inline scripts or styles except nonce-tagged ones (importmap, Turbo's progress bar).
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :none
    policy.base_uri    :none
    policy.form_action :self, "https://wa.me"
    policy.frame_ancestors :none
    policy.connect_src :self
    policy.font_src    :self, :data
    policy.img_src     :self, :data
    policy.object_src  :none
    policy.script_src  :self
    policy.style_src   :self
    policy.manifest_src :self
  end

  config.content_security_policy_nonce_generator = ->(request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src style-src]
end
