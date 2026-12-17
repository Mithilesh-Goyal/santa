FactoryBot.define do
  factory :user do
    sequence(:name) { |n| "Admin #{n}" }
    sequence(:email) { |n| "admin#{n}@example.com" }
    password { "correct-horse-battery" }
    password_confirmation { password }
  end
end
