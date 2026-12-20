# frozen_string_literal: true

require("test_helper")

class AutomodOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of automod") do
    should("match what's returned") do
      create(:automod_rule)

      assert_matches_openapi(AutomodRule, automod_rules_path(format: :json), as: create(:admin_user))
    end
  end
end
