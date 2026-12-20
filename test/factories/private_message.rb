# frozen_string_literal: true

FactoryBot.define do
  factory(:private_message) do
    to(factory: %i[user])
    from(factory: %i[user])
    sequence(:title) { |n| "private_message_title_#{n}" }
    sequence(:body) { |n| "private_message_body_#{n}" }
  end
end
