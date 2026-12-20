# frozen_string_literal: true

require("test_helper")

class ApiDocumentationControllerTest < ActionDispatch::IntegrationTest
  context("The api documentation controller") do
    should("render") do
      get(api_documentation_path)

      assert_response(:success)
      assert_select("script#openapi-spec[type='application/json']")
      assert_equal(OpenApi::Spec.new.to_h, JSON.parse(css_select("script#openapi-spec").first.text))
    end

    should("return the spec") do
      get(spec_api_documentation_path)

      assert_response(:success)
      assert_equal("3.1.0", response.parsed_body["openapi"])
    end
  end
end
