require "rails_helper"

RSpec.describe "Admin authentication" do
  let(:password) { "correct-horse-battery" }

  describe "protected pages" do
    let(:event) { create(:event, :assigned) }

    it "redirect anonymous visitors to the login page" do
      [
        admin_root_path,
        new_admin_event_path,
        admin_event_path(event),
        edit_admin_event_path(event),
        admin_event_assignments_path(event),
        new_admin_event_assignments_path(event),
        confirm_reset_admin_event_assignments_path(event)
      ].each do |path|
        get path
        expect(response).to redirect_to(new_user_session_path), "expected #{path} to require login"
      end
    end

    it "rejects anonymous writes" do
      post admin_event_assignments_path(event)
      expect(response).to redirect_to(new_user_session_path)
      post admin_event_participants_path(event), params: { participant: { name: "Sneaky" } }
      expect(response).to redirect_to(new_user_session_path)
      delete admin_event_path(event)
      expect(response).to redirect_to(new_user_session_path)
      expect(event.reload.assignments.count).to eq(4)
      expect(Event.exists?(event.id)).to be(true)
    end
  end

  describe "login" do
    let!(:user) { create(:user, password: password) }

    it "signs in with valid credentials" do
      post user_session_path, params: { user: { email: user.email, password: password } }
      expect(response).to redirect_to(admin_root_path)
      follow_redirect!
      expect(response).to have_http_status(:ok)
    end

    it "rejects a wrong password" do
      post user_session_path, params: { user: { email: user.email, password: "wrong-password" } }
      expect(response).to have_http_status(:unprocessable_content)
      get admin_root_path
      expect(response).to redirect_to(new_user_session_path)
    end

    it "gives the same answer for unknown emails (no account enumeration)" do
      post user_session_path, params: { user: { email: "nobody@example.com", password: "whatever-password" } }
      unknown = response.body[/Invalid[^<]*/]
      post user_session_path, params: { user: { email: user.email, password: "wrong-password" } }
      expect(response.body[/Invalid[^<]*/]).to eq(unknown)
    end

    it "locks the account after repeated failures, even with the right password afterwards" do
      9.times { post user_session_path, params: { user: { email: user.email, password: "wrong-password" } } }
      post user_session_path, params: { user: { email: user.email, password: password } }
      get admin_root_path
      expect(response).to redirect_to(new_user_session_path)
    end

    it "logs out" do
      sign_in user
      delete destroy_user_session_path
      get admin_root_path
      expect(response).to redirect_to(new_user_session_path)
    end
  end

  describe "registration" do
    let(:params) { { user: { name: "Asha", email: "asha@example.com", password: password, password_confirmation: password } } }

    it "creates an admin account and signs in" do
      expect { post user_registration_path, params: params }.to change(User, :count).by(1)
      expect(response).to redirect_to(admin_root_path)
      expect(User.last).to be_admin
    end

    it "shows validation errors" do
      post user_registration_path, params: { user: params[:user].merge(password: "short", password_confirmation: "short") }
      expect(response).to have_http_status(:unprocessable_content)
      expect(User.count).to eq(0)
    end

    it "can be closed with REGISTRATION_OPEN=false" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("REGISTRATION_OPEN", "true").and_return("false")
      get new_user_registration_path
      expect(response).to redirect_to(new_user_session_path)
      expect { post user_registration_path, params: params }.not_to change(User, :count)
    end
  end
end
