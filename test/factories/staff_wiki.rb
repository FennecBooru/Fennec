# frozen_string_literal: true

FactoryBot.define do
  factory(:staff_wiki) do
    creator(factory: :janitor_user)
    sequence(:title) { |n| "staff_wiki_#{n}" }
    body { "body" }
  end
end
