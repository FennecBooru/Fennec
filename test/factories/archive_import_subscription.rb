# frozen_string_literal: true

FactoryBot.define do
  factory(:archive_import_subscription) do
    creator(factory: %i[owner_user])
    creator_ip_addr { "127.0.0.1" }
    query { "fox" }
  end
end
