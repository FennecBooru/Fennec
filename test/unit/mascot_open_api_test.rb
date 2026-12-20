# frozen_string_literal: true

require("test_helper")

class MascotOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of mascots") do
    should("match what's returned") do
      create(:mascot)

      assert_matches_openapi(Mascot, mascots_path(format: :json))
    end

    should("use a form for files") do
      body = openapi_spec.dig("paths", "/mascots.json", "post", "requestBody", "content", "multipart/form-data", "schema")

      assert_equal({ "type" => "string", "format" => "binary" }, body.dig("properties", "mascot[file]"))
      assert_includes(body["required"], "mascot[file]")
    end
  end
end
