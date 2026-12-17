require "rails_helper"

RSpec.describe BrevoDelivery do
  let(:mail) do
    Mail.new do
      from "Secret Santa <santa@example.com>"
      to "kid@example.com"
      subject "Hello"
      text_part { body "plain text" }
      html_part { content_type "text/html; charset=UTF-8"; body "<p>html</p>" }
    end
  end
  let(:http) { instance_double(Net::HTTP, "use_ssl=": nil, "open_timeout=": nil, "read_timeout=": nil) }
  let(:ok) { instance_double(Net::HTTPResponse, code: "201", body: "{}") }

  before { allow(Net::HTTP).to receive(:new).and_return(http) }

  it "posts the email to Brevo's API with the key" do
    sent = nil
    allow(http).to receive(:request) { |request| sent = request; ok }

    described_class.new(api_key: "k-123").deliver!(mail)

    body = JSON.parse(sent.body)
    expect(sent["api-key"]).to eq("k-123")
    expect(body).to include("subject" => "Hello", "textContent" => "plain text", "htmlContent" => "<p>html</p>")
    expect(body["to"]).to eq([ { "email" => "kid@example.com" } ])
    expect(body["sender"]).to eq("email" => "santa@example.com", "name" => "Secret Santa")
  end

  it "raises when Brevo rejects the request" do
    allow(http).to receive(:request).and_return(instance_double(Net::HTTPResponse, code: "401", body: '{"message":"Key not found"}'))
    expect { described_class.new(api_key: "bad").deliver!(mail) }.to raise_error(BrevoDelivery::Error, /401/)
  end

  it "raises without an API key and makes no request" do
    expect(http).not_to receive(:request)
    expect { described_class.new(api_key: "").deliver!(mail) }.to raise_error(BrevoDelivery::Error, /BREVO_API_KEY/)
  end
end

RSpec.describe "Email privacy" do
  it "does not log email bodies (they contain private links)" do
    expect(ActionMailer::Base.logger).to be_nil
  end
end
