# frozen_string_literal: true

require("test_helper")

class RuleOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of rules") do
    should("match what's returned") do
      create(:rule)
      get(rules_path(format: :json))

      assert_response(:success)
      assert_same_elements(openapi_spec.dig("components", "schemas", "Rule", "required"), response.parsed_body["rules"].first.keys)
      body = openapi_spec["paths"].find { |path, _| path.start_with?("/rules.json") }.last.dig("get", "responses", "200", "content", "application/json", "schema", "properties", "body")

      assert_equal("#/components/schemas/WikiPage", body["$ref"])
      assert_same_elements(openapi_fields_for(openapi_spec.dig("components", "schemas", "WikiPage"), nil), response.parsed_body["body"].keys)
      assert_matches_openapi(RuleCategory, rule_categories_path(format: :json))
    end
  end
end
