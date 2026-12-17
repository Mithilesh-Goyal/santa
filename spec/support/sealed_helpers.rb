module SealedHelpers
  PEOPLE = [
    { name: "Rahul", email: "rahul@example.com" },
    { name: "Priya", email: "priya@example.com" },
    { name: "Amit", email: "amit@example.com" },
    { name: "Neha", email: "neha@example.com" },
    { name: "Rohit", email: "rohit@example.com" }
  ].freeze

  def create_sealed_event(user: create(:user), name: "Family Santa", people: PEOPLE)
    Sealed::EventCreator.call(user: user, name: name, participants: people)
  end

  # The only place a raw token exists is the email, so tests read it from there like a real participant.
  def token_from_email(mail)
    mail.body.encoded[%r{/secret/([\w-]+)}, 1]
  end

  def emailed_tokens
    ActionMailer::Base.deliveries.to_h { |mail| [ mail.to.first, token_from_email(mail) ] }
  end
end

RSpec.configure { |config| config.include SealedHelpers }
