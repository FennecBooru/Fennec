# frozen_string_literal: true

require("test_helper")

class CommentOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of comments") do
    should("match what's returned") do
      user = create(:user)
      comment = create(:comment)
      CommentVote.create!(comment: comment, user: user, user_ip_addr: "127.0.0.1", score: 1)

      assert_matches_openapi(Comment, comments_path(format: :json))
      assert_matches_openapi(CommentVote, url_for(controller: "comments/votes", action: "index", format: :json, only_path: true), as: user)
    end

    should("match what's returned for votes") do
      post_auth(comment_votes_path(create(:comment), format: :json), create(:user), params: { score: 1 })

      assert_response(:success)
      schema = openapi_spec.dig("paths", "/comments/{comment_id}/votes.json", "post", "responses", "200", "content", "application/json", "schema")

      assert_same_elements(schema["required"], response.parsed_body.keys)
    end
  end
end
