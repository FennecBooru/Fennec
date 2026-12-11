# frozen_string_literal: true

FactoryBot.define do
  factory(:oauth_application) do
    sequence(:name) { |n| "app_#{n}" }
    redirect_uri { "https://app.example/callback" }
    scopes { "openid profile email posts:index" }
    confidential { true }
    owner { create(:user, can_manage_oauth_applications: true) }
  end
end
