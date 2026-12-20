# frozen_string_literal: true

require("test_helper")

class RuleOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of rules") do
    should("match what's returned") do
      create(:rule)
      get(rules_path(format: :json))

      assert_response(:success)
      assert_same_elements(openapi_spec.dig("components", "schemas", "Rule", "required"), response.parsed_body["rules"].first.keys)
      assert_matches_openapi(RuleCategory, rule_categories_path(format: :json))
    end
  end
end
