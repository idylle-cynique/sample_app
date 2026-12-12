# frozen_string_literal: true

FactoryBot.define do
  factory :micropost do
    user
    sequence(:content) { |n| "Micropost #{n}" }
  end
end
