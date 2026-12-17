# Rate limiting for the endpoints that can be abused. Counters live in the Rails cache
# (in-memory in production, so run a single Puma process; see README).
class Rack::Attack
  Rack::Attack.cache.store = Rails.cache

  LOGIN_PATH = "/admin/login".freeze

  # Participant links: generic ceiling per IP.
  throttle("invitations/ip", limit: 60, period: 1.minute) do |req|
    req.ip if req.path.start_with?("/invitations/")
  end

  # Revealing is cheap for a real person; tighten it.
  throttle("reveal/ip", limit: 20, period: 1.minute) do |req|
    req.ip if req.post? && req.path.match?(%r{\A/invitations/[^/]+/reveal\z})
  end

  # Sealed Santa participant links and abuse limits (each created event sends emails).
  throttle("sealed-invitations/ip", limit: 60, period: 1.minute) do |req|
    req.ip if req.path.start_with?("/secret/")
  end

  throttle("sealed-reveal/ip", limit: 20, period: 1.minute) do |req|
    req.ip if req.post? && req.path.match?(%r{\A/secret/[^/]+/reveal\z})
  end

  throttle("sealed-create/ip", limit: 6, period: 1.hour) do |req|
    req.ip if req.post? && req.path == "/sealed"
  end

  throttle("sealed-resend/ip", limit: 20, period: 1.hour) do |req|
    req.ip if req.post? && req.path.match?(%r{\A/sealed/\d+/participants/\d+/resend\z})
  end

  # Brute-force protection for admin login (on top of Devise lockable).
  throttle("logins/ip", limit: 10, period: 1.minute) do |req|
    req.ip if req.post? && req.path == LOGIN_PATH
  end

  throttle("logins/email", limit: 8, period: 5.minutes) do |req|
    if req.post? && req.path == LOGIN_PATH
      req.params.dig("user", "email").to_s.downcase.strip.presence
    end
  end

  throttle("registrations/ip", limit: 10, period: 1.hour) do |req|
    req.ip if req.post? && req.path == "/admin"
  end

  # Addresses that keep guessing invitation tokens are banned (see InvitationsController).
  blocklist("banned/invalid-tokens") do |req|
    Rack::Attack::Fail2Ban.banned?("invalid-token:#{req.ip}")
  end

  self.throttled_responder = lambda do |request|
    retry_after = (request.env["rack.attack.match_data"] || {})[:period].to_i
    [ 429, { "content-type" => "text/html; charset=utf-8", "retry-after" => retry_after.to_s },
     [ "<!doctype html><title>Too many requests</title><h1>Slow down a little</h1><p>Too many requests. Please wait a few minutes and try again.</p>" ] ]
  end

  self.blocklisted_responder = lambda do |_request|
    [ 429, { "content-type" => "text/html; charset=utf-8" },
     [ "<!doctype html><title>Too many requests</title><h1>Slow down a little</h1><p>Too many failed attempts. Please try again later.</p>" ] ]
  end
end
