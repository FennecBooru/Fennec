# frozen_string_literal: true

require("test_helper")

class E621PostTest < ActiveSupport::TestCase
  def post(**data)
    ArchiveImports::E621Post.new({ "id" => 12, "rating" => "e", "tags" => { "general" => ["Solo"], "artist" => ["someone"], "species" => ["fox"] }, "sources" => ["https://example.com/a"], "relationships" => { "parent_id" => 10 } }.merge(data.stringify_keys))
  end

  context("A post from e621") do
    should("have its tags with their categories, and its rating") do
      assert_equal("solo artist:someone species:fox rating:e", post.tag_string)
    end

    should("leave the category of tags that already exist") do
      create(:tag, name: "fox", category_id: TagCategory.general)

      assert_equal("solo artist:someone fox rating:e", post.tag_string)
    end

    should("leave out categories that don't exist here") do
      assert_equal("solo whatever rating:s", post(rating: "s", tags: { "general" => ["solo"], "nonexistent" => ["whatever"] }).tag_string)
    end

    should("link to it in its sources") do
      assert_equal("https://e621.net/posts/12\nhttps://example.com/a", post.source)
      assert_equal("https://e926.net/posts/12", post(category: "e926", sources: []).source)
    end

    should("have its parent") do
      assert_equal(10, post.parent_id)
      assert_nil(post(relationships: {}).parent_id)
    end

    should("use the categories looked up for newer posts") do
      data = { "id" => 12, "tags" => %w[solo someone fox], "files" => { "meta" => { "md5" => "abc" }, "original" => { "url" => "https://static1.e621.net/a.jpg" } } }
      create(:tag, name: "fox", category_id: TagCategory.species)
      client = mock
      client.expects(:tag_categories).with(%w[solo someone]).returns({ "solo" => 0, "someone" => 1 })
      ArchiveImports::E621Post.add_tag_categories([data], client)
      post = ArchiveImports::E621Post.new(data)

      assert_same_elements(%w[solo artist:someone fox], post.tag_string.split)
      assert_equal("abc", post.md5)
      assert_equal("https://static1.e621.net/a.jpg", post.file_url)
    end

    should("only be used for e621's format") do
      assert(ArchiveImports::E621Post.format?({ "id" => 1, "tags" => {} }))
      assert(ArchiveImports::E621Post.format?({ "id" => 1, "tags" => ["a"], "files" => {} }))
      assert_not(ArchiveImports::E621Post.format?({ "id" => 1, "tags" => ["a"] }))
      assert_not(ArchiveImports::E621Post.format?(nil))
    end
  end
end
