require "rails_helper"

# Smoke tests: every admin screen renders for the owner.
RSpec.describe "Admin pages" do
  let(:admin) { create(:user) }
  let(:draft) { create(:event, :with_participants, user: admin) }
  let(:assigned) { create(:event, :assigned, user: admin) }

  before { sign_in admin }

  it "renders every screen" do
    [
      admin_root_path, new_admin_event_path, admin_event_path(draft), edit_admin_event_path(draft),
      new_admin_event_assignments_path(draft), edit_admin_event_participant_path(draft, draft.participants.first),
      admin_event_path(assigned), admin_event_assignments_path(assigned), confirm_reset_admin_event_assignments_path(assigned),
      edit_user_registration_path
    ].each do |path|
      get path
      expect(response).to have_http_status(:ok), "expected #{path} to render"
    end
  end

  it "asks for confirmation before destructive actions" do
    get admin_event_path(draft)
    expect(response.body.scan("data-turbo-confirm").size).to be >= 1 + draft.participants.size * 2
  end

  it "lets the admin change their name on the account page" do
    put user_registration_path, params: { user: { name: "New Name", email: admin.email, current_password: admin.password } }
    expect(admin.reload.name).to eq("New Name")
  end

  it "requires the current password to change the account" do
    put user_registration_path, params: { user: { name: "Hacked", current_password: "wrong-password" } }
    expect(admin.reload.name).not_to eq("Hacked")
  end
end
