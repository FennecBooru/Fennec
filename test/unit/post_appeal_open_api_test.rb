# frozen_string_literal: true

require("test_helper")

class PostAppealOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of post appeals") do
    should("match what's returned") do
      create(:post_appeal)

      assert_matches_openapi(PostAppeal, post_appeals_path(format: :json))
    end
  end
end
