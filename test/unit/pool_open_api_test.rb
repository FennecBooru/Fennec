# frozen_string_literal: true

require("test_helper")

class PoolOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of pools") do
    setup { @pool = create(:pool) }

    should("match what's returned") do
      assert_matches_openapi(Pool, pools_path(format: :json))
      assert_matches_openapi(PoolVersion, pool_versions_path(format: :json))
    end

    should("include the actions added to posts") do
      assert_equal(["Posts"], openapi_spec.dig("paths", "/posts/{id}/add_to_pool.json", "post", "tags"))
      assert_equal(["Posts"], openapi_spec.dig("paths", "/posts/{id}/remove_from_pool.json", "post", "tags"))
    end

    should("show what's only for staff") do
      params = openapi_spec.dig("paths", "/pools.json", "get", "parameters").index_by { |param| param["name"] }

      assert_match(/Admin\+ only/, params.dig("search[ip_addr]", "schema", "description"))
      assert_no_match(/only/, params.dig("search[name_matches]", "schema", "description"))
    end

    should("return the documented statuses") do
      user = create(:trusted_user, created_at: 1.month.ago)
      version = @pool.versions.first
      put_auth(pool_path(@pool, format: :json), user, params: { pool: { description: "new" } })

      assert_response(:no_content)
      put_auth(revert_pool_path(@pool, format: :json), user, params: { version_id: version.id })

      assert_response(:no_content)
      post_auth(add_to_pool_post_path(create(:post), format: :json), user, params: { pool_id: @pool.id })

      assert_response(:created)
    end
  end
end
