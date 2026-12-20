# frozen_string_literal: true

require("test_helper")

class PostSetOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of post sets") do
    should("match what's returned") do
      set = create(:post_set, is_public: true, creator: create(:user, created_at: 1.month.ago))

      assert_matches_openapi(PostSet, post_sets_path(format: :json))
      assert_matches_openapi(PostSetVersion, post_set_versions_path(format: :json))
      post_auth(add_posts_post_set_path(set, format: :json), set.creator, params: { post_ids: [create(:post).id] })

      assert_response(:ok)
    end
  end
end
