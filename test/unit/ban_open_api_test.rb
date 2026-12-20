# frozen_string_literal: true

require("test_helper")

class BanOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of bans") do
    should("match what's returned") do
      create(:ban)

      assert_matches_openapi(Ban, bans_path(format: :json))
    end
  end
end
