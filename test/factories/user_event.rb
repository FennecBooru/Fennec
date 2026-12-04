# frozen_string_literal: true

FactoryBot.define do
  factory(:user_event) do
    user
    user_ip_addr { "127.0.0.1" }
    session_id { SecureRandom.hex(16) }
  end
end
