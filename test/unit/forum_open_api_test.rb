# frozen_string_literal: true

require("test_helper")

class ForumOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of forums") do
    should("match what's returned") do
      topic = create(:forum_topic)
      vote = create(:forum_post_vote, forum_post: topic.original_post, score: 1)

      assert_matches_openapi(ForumCategory, forum_categories_path(format: :json))
      assert_matches_openapi(ForumTopic, forum_topics_path(format: :json))
      assert_matches_openapi(ForumPost, forum_posts_path(format: :json))
      assert_matches_openapi(ForumPostVote, url_for(controller: "forums/posts/votes", action: "index", format: :json, only_path: true), as: vote.user)
    end

    should("not include the page for moving all topics") do
      assert_equal(%w[post], openapi_spec.dig("paths", "/forums/categories/{id}/move_all_topics.json").keys)
    end
  end
end
