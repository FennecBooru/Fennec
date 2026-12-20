# frozen_string_literal: true

require("test_helper")

class UserFeedbackOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of user feedback") do
    should("match what's returned") do
      create(:user_feedback)

      assert_matches_openapi(UserFeedback, user_feedbacks_path(format: :json))
    end
  end
end
