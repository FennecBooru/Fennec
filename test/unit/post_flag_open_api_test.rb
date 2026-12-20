# frozen_string_literal: true

require("test_helper")

class PostFlagOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of post flags") do
    should("match what's returned") do
      flag = create(:post_flag)

      assert_matches_openapi(PostFlag, post_flags_path(format: :json), optional: %w[creator_id])
      assert_matches_openapi(PostFlagReason, post_flag_reasons_path(format: :json))
      { flag.creator => true, create(:user) => false }.each do |user, included|
        get_auth(post_flag_path(flag, format: :json), user)

        assert_equal(included, response.parsed_body.key?("creator_id"))
      end
    end

    should("only include unflagging by post") do
      assert_equal(%w[get], openapi_spec.dig("paths", "/posts/flags/{id}.json").keys)
      assert(openapi_spec.dig("paths", "/posts/{post_id}/flag.json", "delete"))
    end
  end
end
