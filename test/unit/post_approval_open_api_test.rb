# frozen_string_literal: true

require("test_helper")

class PostApprovalOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of post approvals") do
    should("match what's returned") do
      create(:post_approval)
      create(:post_disapproval)

      assert_matches_openapi(PostApproval, post_approvals_path(format: :json))
      assert_matches_openapi(PostDisapproval, post_disapprovals_path(format: :json), as: create(:janitor_user))
    end
  end
end
