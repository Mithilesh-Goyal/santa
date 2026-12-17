FactoryBot.define do
  factory :participant do
    event
    sequence(:name) { |n| "Participant #{n}" }
  end
end
