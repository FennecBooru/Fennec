# frozen_string_literal: true

require("test_helper")

class RecordBuilderOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of the record builder") do
    should("match what's returned") do
      create(:quick_rule)

      assert_matches_openapi(QuickRule, quick_rules_path(format: :json))
    end
  end
end
