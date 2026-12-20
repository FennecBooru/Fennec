# frozen_string_literal: true

require("test_helper")

class UploadWhitelistOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of upload whitelists") do
    should("match what's returned") do
      create(:upload_whitelist, pattern: "https://a.example/*")

      assert_matches_openapi(UploadWhitelist, upload_whitelists_path(format: :json))
    end
  end
end
