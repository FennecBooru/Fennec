# frozen_string_literal: true

require("test_helper")

class WikiOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of the wiki") do
    should("match what's returned") do
      create(:help_page)

      assert_matches_openapi(WikiPage, wiki_pages_path(format: :json))
      assert_matches_openapi(WikiPageVersion, wiki_page_versions_path(format: :json))
      assert_matches_openapi(HelpPage, help_pages_path(format: :json))
    end
  end
end
