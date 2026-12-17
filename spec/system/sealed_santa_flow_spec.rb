require "rails_helper"

RSpec.describe "Sealed Santa end to end", type: :system do
  let(:password) { "correct-horse-battery" }
  let!(:admin) { create(:user, email: "organiser@example.com", password: password) }

  def fill_rows(people)
    names = all("input[name='participants[][name]']")
    emails = all("input[name='participants[][email]']")
    people.each_with_index do |person, i|
      names[i].set(person[:name])
      emails[i].set(person[:email])
    end
  end

  it "organiser creates an event, everyone is emailed, each participant privately reveals their person" do
    visit new_user_session_path
    fill_in "Email", with: "organiser@example.com"
    fill_in "Password", with: password
    click_on "Log in"

    click_on "🔒 Sealed Santa", match: :first
    click_on "New sealed event", match: :first
    fill_in "Event name", with: "Friends Santa"
    fill_rows(SealedHelpers::PEOPLE.first(3))
    click_on "Draw names & send emails"

    expect(page).to have_content("Done! The names are drawn")
    expect(page).to have_content("Friends Santa")
    expect(page).to have_content("can't show who got whom")

    # Emails went out, one per person, with a private link and no names of recipients
    mails = ActionMailer::Base.deliveries
    expect(mails.map { |m| m.to.first }).to match_array(SealedHelpers::PEOPLE.first(3).map { |p| p[:email] })
    expect(mails.map(&:subject)).to all(include("Friends Santa"))

    # The organiser's page does not contain anything that reveals the draw
    expect(page.html).not_to include("/secret/")

    # Each participant opens only their own link
    event = SealedEvent.last
    received = mails.map do |mail|
      Capybara.reset_sessions!
      participant = event.participants.find_by!(email: mail.to.first)
      visit sealed_invitation_path(token: token_from_email(mail))

      expect(page).to have_content("Hello #{participant.name}!")
      expect(page).to have_content("Your Secret Santa assignment is ready.")
      expect(page).not_to have_content("You have to give a gift to")
      click_on "Reveal My Secret Santa"
      expect(page).to have_content("You have to give a gift to")
      expect(page).to have_content("#{participant.receiver.name}!")
      expect(participant.receiver).not_to eq(participant)
      participant.receiver.name
    end
    expect(received).to match_array(event.participants.map(&:name))

    # The organiser sees who has viewed their result, still without any assignment
    Capybara.reset_sessions!
    visit new_user_session_path
    fill_in "Email", with: "organiser@example.com"
    fill_in "Password", with: password
    click_on "Log in"
    visit sealed_event_path(event)
    expect(page).to have_content("Viewed", count: 3)
    expect(page).not_to have_content("You have to give a gift to")
  end

  it "shows a friendly error and keeps the form when an address is rejected by the mail server" do
    sign_in admin
    allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError, "550 no such user")
    visit new_sealed_event_path
    fill_in "Event name", with: "Failing Santa"
    fill_rows(SealedHelpers::PEOPLE.first(2))
    click_on "Draw names & send emails"

    expect(page).to have_content("Nothing was saved or drawn")
    expect(page).to have_field("Event name", with: "Failing Santa")
    expect(SealedEvent.count).to eq(0)
  end
end
