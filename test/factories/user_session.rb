# frozen_string_literal: true

FactoryBot.define do
  factory(:user_session) do
    user
    secret_digest { UserSession.digest(SecureRandom.urlsafe_base64(32)) }
    created_ip { "127.0.0.1" }
    last_ip { "127.0.0.1" }
    user_agent { "Mozilla/5.0" }
    last_seen_at { Time.now }
    expires_at { UserSession::IDLE_TIMEOUT.from_now }
  end
end
