# frozen_string_literal: true

require("test_helper")

class TakedownOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of takedowns") do
    setup { stub_admin_config(:enable_takedowns, true) }

    should("match what's returned") do
      create(:takedown)

      assert_matches_openapi(Takedown, takedowns_path(format: :json), optional: %w[source reason notes])
    end
  end
end
