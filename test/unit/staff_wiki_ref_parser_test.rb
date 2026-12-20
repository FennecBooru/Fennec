# frozen_string_literal: true

require("test_helper")

class StaffWikiRefParserTest < ActiveSupport::TestCase
  context("The reference parser") do
    setup do
      @user = create(:user, name: "some_user")
      @staff_wiki = create(:staff_wiki)
    end

    should("parse links to users and pages") do
      result = StaffWikiRefParser.parse("https://example.com/users/#{@user.id}\n/users/some_user?foo=bar  http://localhost/staff_wiki/#{@staff_wiki.id}#top")

      assert_equal([
        { related_type: "User", related_id: @user.id },
        { related_type: "User", related_id: @user.id },
        { related_type: "StaffWiki", related_id: @staff_wiki.id },
      ], result.references)
      assert_empty(result.failures)
    end

    should("parse links to artists") do
      artist = create(:artist, name: "some_artist")
      result = StaffWikiRefParser.parse("/artists/#{artist.id} /artists/some_artist")

      assert_equal([artist.id] * 2, result.references.pluck(:related_id))
    end

    should("list what it couldn't find") do
      result = StaffWikiRefParser.parse("/users/missing_user /posts/1 hello")

      assert_empty(result.references)
      assert_equal(%w[/users/missing_user /posts/1 hello], result.failures.pluck(:input))
    end
  end
end
