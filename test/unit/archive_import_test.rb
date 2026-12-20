# frozen_string_literal: true

require("test_helper")

class ArchiveImportTest < ActiveSupport::TestCase
  setup do
    @root = Pathname.new(Dir.mktmpdir)
    stub_env_config(:archive_import_path, @root.to_s)
    @user = create(:owner_user)
  end

  teardown do
    FileUtils.rm_rf(@root)
  end

  def add_file(path, fixture = "test.jpg", json: nil, txt: nil)
    file = @root.join(path)
    FileUtils.mkdir_p(file.dirname)
    FileUtils.cp(file_fixture(fixture), file)
    File.write("#{file}.json", json.to_json) if json
    File.write(file.sub_ext(".txt"), txt) if txt
    file
  end

  def e621_json(id, **data)
    { "id" => id, "rating" => "s", "tags" => { "general" => ["solo"], "artist" => ["imported_artist"] }, "sources" => [], "description" => "hello" }.merge(data.stringify_keys)
  end

  def run_import(**)
    ArchiveImport.create!(creator: @user, creator_ip_addr: "127.0.0.1", **).tap(&:process!)
  end

  context("An archive import") do
    should("only be for folders inside the import folder") do
      FileUtils.mkdir_p(@root.join("done"))

      assert_equal(["Path has to be inside #{@root.realpath}"], ArchiveImport.new(creator: @user, path: "..").tap(&:validate).errors.full_messages)
      assert_equal(["Path does not exist"], ArchiveImport.new(creator: @user, path: "missing").tap(&:validate).errors.full_messages)
      assert_equal(["Path can't be the done folder"], ArchiveImport.new(creator: @user, path: "done").tap(&:validate).errors.full_messages)
      assert_predicate(ArchiveImport.new(creator: @user, path: ""), :valid?)
    end

    should("import files with gallery-dl's e621 metadata") do
      add_file("e621/12.jpg", json: e621_json(12, sources: ["https://example.com/a"]))
      import = run_import(path: "e621")
      item = import.items.sole

      assert_predicate(import, :completed?)
      assert_predicate(item, :imported?)
      assert_equal(12, item.e621_id)
      assert_empty(%w[imported_artist solo] - item.post.tag_array)
      assert_equal(TagCategory.artist, Tag.find_by(name: "imported_artist").category_id)
      assert_equal("https://e621.net/posts/12\nhttps://example.com/a", item.post.source)
      assert_equal("hello", item.post.description)
      assert_equal(@user, item.post.uploader)
    end

    should("import files with text files of tags, or tagme") do
      add_file("a.jpg", txt: "one tag\nsecond\n")
      add_file("b.png", "test.png")
      add_file("notes.json")
      import = run_import

      assert_equal(%w[a.jpg b.png], import.items.order(:path).pluck(:path))
      assert_empty(%w[one_tag second] - import.items.find_by(path: "a.jpg").post.tag_array)
      assert_includes(import.items.find_by(path: "b.png").post.tag_array, "tagme")
    end

    should("link to posts that are already here") do
      add_file("a.jpg")
      first = run_import
      add_file("copy.jpg")
      second = run_import

      assert_predicate(first.items.sole, :imported?)
      assert_predicate(second.items.find_by(path: "copy.jpg"), :duplicate?)
      assert_equal(first.items.sole.post_id, second.items.find_by(path: "copy.jpg").post_id)
    end

    should("merge tags and sources into posts that are already here when asked to") do
      add_file("a.jpg", txt: "first")
      post = run_import.items.sole.post
      FileUtils.rm_rf(@root.join("a.jpg"))
      add_file("b.jpg", json: e621_json(12, rating: "e", tags: { "general" => ["second"] }))
      run_import

      assert_not_includes(post.reload.tag_array, "second")

      run_import(merge_tags: true)
      post.reload

      assert_empty(%w[first second] - post.tag_array)
      assert_includes(post.source, "https://e621.net/posts/12")
      assert_equal("q", post.rating)
    end

    should("look up the categories of new tags in e621's newer format") do
      ArchiveImports::E621Client.stubs(:interval).returns(0)
      stub_request(:get, "https://e621.net/tags.json").with(query: hash_including({})).to_return(body: [{ name: "newer_artist", category: 1 }].to_json)
      add_file("12.jpg", json: e621_json(12, tags: %w[solo newer_artist], files: { "meta" => {} }))
      run_import

      assert_equal(TagCategory.artist, Tag.find_by(name: "newer_artist").category_id)
    end

    should("still import newer metadata when e621 can't be reached") do
      ArchiveImports::E621Client.stubs(:interval).returns(0)
      stub_request(:get, "https://e621.net/tags.json").with(query: hash_including({})).to_timeout
      add_file("12.jpg", json: e621_json(12, tags: %w[offline_one], files: { "meta" => {} }))
      add_file("13.png", "test.png", json: e621_json(13, tags: %w[offline_two], files: { "meta" => {} }))
      import = run_import

      assert_equal(%w[imported imported], import.items.pluck(:status))
      assert_requested(:get, "https://e621.net/tags.json", query: hash_including({}), times: 1)
    end

    should("set parents, also when the child is imported first") do
      add_file("1-child.jpg", json: e621_json(20, relationships: { "parent_id" => 10 }))
      add_file("2-parent.png", "test.png", json: e621_json(10))
      import = run_import
      child, parent = import.items.order(:path).map(&:post)

      assert_equal(parent.id, child.reload.parent_id)
    end

    should("make e621 pools from gallery-dl's metadata when asked to") do
      ArchiveImports::E621Client.stubs(:interval).returns(0)
      stub_request(:get, "https://e621.net/pools/5.json").to_return(body: { id: 5, name: "Pool", category: "collection", post_ids: [12] }.to_json)
      add_file("12.jpg", json: e621_json(12, pools: [5]))
      import = run_import(import_pools: true)

      assert_equal([import.items.sole.post_id], Pool.find(ArchiveImportPool.sole.pool_id).post_ids)
      assert_equal("collection", Pool.find(ArchiveImportPool.sole.pool_id).category)
    end

    should("move imported files when asked to") do
      add_file("sub/12.jpg", json: e621_json(12))
      run_import(path: "sub", move_done: true)

      assert_not(@root.join("sub/12.jpg").exist?)
      assert_predicate(@root.join("done/sub/12.jpg"), :exist?)
      assert_predicate(@root.join("done/sub/12.jpg.json"), :exist?)
      assert_predicate(run_import(path: "sub").items, :none?)
    end

    should("record files that fail, and retry them") do
      add_file("broken.jpg", "test-corrupt.jpg")
      import = run_import

      assert_predicate(import.items.sole, :failed?)
      assert_predicate(import.items.sole.status_message, :present?)

      FileUtils.cp(file_fixture("test.jpg"), @root.join("broken.jpg"))
      import.stubs(:queue)
      import.retry!
      import.process!

      assert_predicate(import.items.sole, :imported?)
    end
  end
end
