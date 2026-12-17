FactoryBot.define do
  factory :event do
    user
    sequence(:name) { |n| "Secret Santa #{n}" }

    trait :with_participants do
      transient { participant_count { 4 } }

      after(:create) do |event, evaluator|
        evaluator.participant_count.times { |i| create(:participant, event: event, name: "Person #{i + 1}") }
      end
    end

    trait :assigned do
      with_participants
      after(:create) { |event| Draw::AssignmentGenerator.call(event, user: event.user) }
    end
  end
end
