# frozen_string_literal: true

require("test_helper")

class PostReplacementOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of post replacements") do
    should("match what's returned") do
      create(:post_replacement, post: create(:post))

      assert_matches_openapi(PostReplacement, post_replacements_path(format: :json))
      assert_matches_openapi(PostReplacementMediaAsset, post_replacement_media_assets_path(format: :json), as: create(:janitor_user))
    end
  end
end
