# frozen_string_literal: true

require("test_helper")

class CharacterOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of characters") do
    setup { @character = create(:character, name: "foo", url_string: "https://example.com") }

    should("match what's returned") do
      assert_matches_openapi(Character, characters_path(format: :json), included: %w[urls])
      assert_matches_openapi(CharacterUrl, character_urls_path(format: :json), included: %w[character])
      assert_matches_openapi(CharacterVersion, character_versions_path(format: :json))
    end

    should("allow using the name as the id") do
      get(character_path("foo", format: :json))

      assert_response(:success)
      assert_equal(@character.id, response.parsed_body["id"])
    end
  end
end
