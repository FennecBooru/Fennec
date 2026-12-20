# frozen_string_literal: true

require("test_helper")

class ArtistOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of artists") do
    setup { @artist = create(:artist, name: "foo", url_string: "https://example.com") }

    should("match what's returned") do
      assert_matches_openapi(Artist, artists_path(format: :json), included: %w[urls])
      assert_matches_openapi(ArtistUrl, artist_urls_path(format: :json), included: %w[artist])
      assert_matches_openapi(ArtistVersion, artist_versions_path(format: :json))
    end

    should("allow using the name as the id") do
      get(artist_path("foo", format: :json))

      assert_response(:success)
      assert_equal(@artist.id, response.parsed_body["id"])
    end
  end
end
