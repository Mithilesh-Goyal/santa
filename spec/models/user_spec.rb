require "rails_helper"

RSpec.describe User do
  it "is a valid admin by default" do
    user = create(:user)
    expect(user).to be_admin
  end

  it "requires a name and a unique email" do
    create(:user, email: "a@example.com")
    expect(build(:user, name: "")).not_to be_valid
    expect(build(:user, email: "A@example.com")).not_to be_valid
  end

  it "requires a password of at least 10 characters" do
    expect(build(:user, password: "short", password_confirmation: "short")).not_to be_valid
  end

  it "locks the account after too many failed sign-ins" do
    user = create(:user)
    9.times { user.valid_for_authentication? { false } }
    expect(user.reload).to be_access_locked
  end
end
