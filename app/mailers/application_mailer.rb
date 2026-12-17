class ApplicationMailer < ActionMailer::Base
  default from: -> { ENV.fetch("MAIL_FROM", "Secret Santa <no-reply@example.com>") }
  layout false
end
