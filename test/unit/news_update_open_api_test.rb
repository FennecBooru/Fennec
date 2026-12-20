# frozen_string_literal: true

require("test_helper")

class NewsUpdateOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of news updates") do
    should("match what's returned") do
      create(:news_update)

      assert_matches_openapi(NewsUpdate, news_updates_path(format: :json))
    end
  end
end
