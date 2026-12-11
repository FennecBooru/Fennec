# frozen_string_literal: true

FactoryBot.define do
  factory(:idempotency_token) do
    user
    resource_type { "Comment" }

    factory(:expired_idempotency_token) do
      expires_at { 2.hours.ago }
    end
  end
end
