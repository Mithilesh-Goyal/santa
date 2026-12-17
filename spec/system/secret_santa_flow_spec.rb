require "rails_helper"

RSpec.describe "Secret Santa end to end", type: :system do
  let(:password) { "correct-horse-battery" }
  let(:names) { %w[Rahul Priya Amit Neha Rohit Sneha Karan Anjali] }

  def sign_up_admin
    visit root_path
    click_on "Create an event", match: :first
    fill_in "Name", with: "Asha Admin"
    fill_in "Email", with: "asha@example.com"
    fill_in "user_password", with: password
    fill_in "Confirm password", with: password
    click_on "Create account"
  end

  it "lets an admin run an event and each participant see only their own person" do
    # Admin registers, creates an event and adds participants
    sign_up_admin
    expect(page).to have_content("My events")

    click_on "New event", match: :first
    fill_in "Event name", with: "Friends Secret Santa"
    click_on "Create Event"
    expect(page).to have_content("Friends Secret Santa")
    expect(page).to have_button("Generate assignments", disabled: true)

    within("form[action$='/participants']") do
      fill_in "participant_name", with: names.first
      click_on "Add"
    end
    expect(page).to have_content("Rahul added.")

    fill_in "names", with: names.drop(1).join("\n")
    click_on "Add all"
    expect(page).to have_content("7 participant(s) added.")
    expect(page).to have_content("8 participants")

    # Edit and remove before the draw
    within(find("tr", text: "Anjali")) { click_on "Edit" }
    fill_in "Name", with: "Anjali K"
    click_on "Save"
    expect(page).to have_content("Anjali K")
    within(find("tr", text: "Anjali K")) { click_on "Remove" }
    expect(page).to have_content("7 participants")

    # Generate with confirmation
    click_on "Generate assignments"
    expect(page).to have_content("Yes, draw names")
    click_on "Yes, draw names"
    expect(page).to have_content("All assignments")

    event = Event.last
    expect(event).to be_assigned
    expect(event.assignments.count).to eq(7)

    # Admin sees the complete mapping
    event.assignments.includes(:giver, :receiver).each do |assignment|
      row = find("tr", text: /\A#{Regexp.escape(assignment.giver.name)}\s/)
      expect(row).to have_content(assignment.receiver.name)
      expect(row).to have_content("Pending")
    end

    # Admin copies / shares links: every participant has a unique link on the event page
    visit admin_event_path(event)
    links = event.participants.map { |p| invitation_url(token: p.invitation_token) }
    links.each { |link| expect(page.html).to include(link.sub("http://www.example.com", "")) | include(link) }
    expect(page).to have_button("Copy link", count: 7)
    expect(page).to have_link("WhatsApp", count: 7)
    expect(page).to have_content("Copy all links")

    # A participant, not logged in, opens their personal link
    participant = event.participants.find_by!(name: "Priya")
    receiver = participant.receiver
    Capybara.reset_sessions!

    visit invitation_path(token: participant.invitation_token)
    expect(page).to have_content("Hello Priya!")
    expect(page).to have_content("Your Secret Santa assignment is ready.")
    expect(page).not_to have_content(receiver.name)
    expect(page).not_to have_content("You have to give a gift to")

    click_on "Reveal My Secret Santa"
    expect(page).to have_content("You have to give a gift to")
    expect(page).to have_content("#{receiver.name}!")
    event.participants.where.not(id: receiver.id).each { |other| expect(page).not_to have_content(/\b#{Regexp.escape(other.name)}\b/) unless other.name == "Priya" }

    # Revisiting shows the button again and the same result
    visit invitation_path(token: participant.invitation_token)
    click_on "Reveal My Secret Santa"
    expect(page).to have_content("#{receiver.name}!")

    # Participant can't reach the admin area
    visit admin_event_assignments_path(event)
    expect(page).to have_content("Admin login")
    expect(page).not_to have_content(receiver.name)

    # Admin sees the viewed status
    visit new_user_session_path
    fill_in "Email", with: "asha@example.com"
    fill_in "Password", with: password
    click_on "Log in"
    visit admin_event_assignments_path(event)
    expect(find("tr", text: /\APriya\s/)).to have_content("Viewed")
    expect(page).to have_content("Pending")

    # Reset requires confirmation, then participants can be edited again
    click_on "Reset assignments"
    fill_in "Type RESET to confirm", with: "RESET"
    click_on "Reset assignments"
    expect(page).to have_content("Assignments were reset")
    expect(event.reload).to be_draft
    expect(page).to have_content("Assignments reset")
  end

  it "shows a friendly page for a wrong link" do
    visit invitation_path(token: "not-a-real-token")
    expect(page).to have_content("find that")
    expect(page.status_code).to eq(404)
  end

  it "shows the waiting screen before the draw" do
    participant = create(:participant, name: "Early Bird")
    visit invitation_path(token: participant.invitation_token)
    expect(page).to have_content("Hello Early Bird!")
    expect(page).to have_content("draw hasn't happened yet")
    expect(page).not_to have_button("Reveal My Secret Santa")
  end
end
