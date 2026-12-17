require "net/http"
require "json"

# ActionMailer delivery method that sends through Brevo's HTTPS API (port 443). It exists because
# some hosts (e.g. Render's free web services) block outbound SMTP ports.
class BrevoDelivery
  ENDPOINT = "https://api.brevo.com/v3/smtp/email".freeze

  class Error < StandardError; end

  attr_reader :settings

  def initialize(settings = {})
    @settings = settings
  end

  def deliver!(mail)
    api_key = settings[:api_key].to_s
    raise Error, "BREVO_API_KEY is not set" if api_key.empty?

    response = post(api_key, payload_for(mail))
    return if response.code.to_i.between?(200, 299)

    raise Error, "Brevo responded #{response.code}: #{response.body.to_s.truncate(200)}"
  end

  private

  def payload_for(mail)
    sender = Mail::Address.new(mail[:from].to_s)
    payload = {
      sender: { email: sender.address, name: sender.display_name }.compact,
      to: Array(mail.to).map { |address| { email: address } },
      subject: mail.subject.to_s
    }
    payload[:htmlContent] = mail.html_part.body.decoded if mail.html_part
    payload[:textContent] = mail.text_part.body.decoded if mail.text_part
    payload[:textContent] = mail.body.decoded if payload[:htmlContent].nil? && payload[:textContent].nil?
    payload
  end

  def post(api_key, payload)
    uri = URI(settings[:endpoint] || ENDPOINT)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = 5
    http.read_timeout = 15

    request = Net::HTTP::Post.new(uri)
    request["api-key"] = api_key
    request["content-type"] = "application/json"
    request["accept"] = "application/json"
    request.body = JSON.generate(payload)
    http.request(request)
  end
end
