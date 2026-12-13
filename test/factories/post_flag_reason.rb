# frozen_string_literal: true

FactoryBot.define do
  factory(:post_flag_reason) do
    creator(factory: %i[admin_user])
    sequence(:name) { |n| "reason_#{n}" }
    sequence(:reason) { |n| "Reason #{n}" }
    text { "Some text" }
  end
end
