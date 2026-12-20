# frozen_string_literal: true

require("test_helper")

class E621ImportTest < ActiveSupport::TestCase
  setup do
    ArchiveImports::E621Client.interval = 0
    ArchiveImports::E621Client.page_size = 2
    @user = create(:owner_user)
  end

  teardown do
    ArchiveImports::E621Client.interval = 1
    ArchiveImports::E621Client.page_size = 320
  end

  def e621_post(id, fixture, **data)
    md5 = Digest::MD5.file(file_fixture(fixture)).hexdigest
    url = "https://static1.e621.net/data/#{md5[0, 2]}/#{md5[2, 2]}/#{md5}#{File.extname(fixture)}"
    stub_request(:get, url).to_return(body: file_fixture(fixture).binread)
    { "id" => id, "rating" => "s", "files" => { "meta" => { "md5" => md5 }, "original" => { "url" => url } }, "tags" => %w[solo e621_artist], "sources" => [], "description" => "", "pools" => [], "relationships" => {}, "flags" => { "deleted" => false } }.merge(data.stringify_keys)
  end

  def stub_search(query, *pages)
    pages.each_with_index do |posts, index|
      page = index == 0 ? nil : "b#{pages[index - 1].pluck('id').min}"
      stub_request(:get, "https://e621.net/posts.json").with(query: { tags: query, limit: "2", page: page }.compact).to_return(body: posts.to_json)
    end
    stub_request(:get, "https://e621.net/tags.json").with(query: hash_including({})).to_return(body: [{ name: "e621_artist", category: 1 }, { name: "solo", category: 0 }].to_json)
  end

  def run_import(query, **)
    ArchiveImport.create!(creator: @user, creator_ip_addr: "127.0.0.1", kind: "e621", query: query, **).tap(&:process!)
  end

  context("An e621 import") do
    should("need a search") do
      assert_equal(["Query can't be blank"], ArchiveImport.new(creator: @user, kind: "e621").tap(&:validate).errors.full_messages)
    end

    should("import every page of a search") do
      stub_search("fox", [e621_post(30, "test.jpg"), e621_post(20, "test.png", relationships: { "parent_id" => 10 })], [e621_post(10, "test-square.png")])
      import = run_import("fox")

      assert_predicate(import, :completed?)
      assert_equal(%w[imported imported imported], import.items.pluck(:status))
      posts = import.items.order(:e621_id).map(&:post)

      assert_includes(posts.first.tag_array, "e621_artist")
      assert_equal(TagCategory.artist, Tag.find_by(name: "e621_artist").category_id)
      assert_equal("https://e621.net/posts/10", posts.first.source)
      assert_equal(posts.first.id, posts.second.parent_id)
    end

    should("send its user agent and the api key") do
      stub_env_config(:archive_import_e621_user, "someone")
      stub_env_config(:archive_import_e621_api_key, "secret")
      stub_search("fox", [])
      run_import("fox")

      assert_requested(:get, "https://e621.net/posts.json", query: hash_including({}), basic_auth: %w[someone secret], headers: { "User-Agent" => /archive import \(by someone on e621\)\z/ })
    end

    should("skip deleted posts, and not download ones that are already here") do
      existing = e621_post(30, "test.jpg")
      stub_search("fox", [existing.merge("id" => 31), e621_post(20, "test.png", files: { "meta" => {}, "original" => { "url" => nil } }, flags: { "deleted" => true })], [])
      stub_search("other", [existing])
      run_import("other")
      WebMock::RequestRegistry.instance.reset!
      import = run_import("fox")

      assert_equal(%w[duplicate skipped], import.items.order(e621_id: :desc).pluck(:status))
      assert_equal("Deleted on e621", import.items.skipped.sole.status_message)
      assert_not_requested(:get, existing.dig("files", "original", "url"))
    end

    should("record downloads that fail") do
      post = e621_post(30, "test.jpg")
      stub_request(:get, post.dig("files", "original", "url")).to_return(status: 503)
      stub_search("fox", [post])
      import = run_import("fox")

      assert_predicate(import.items.sole, :failed?)
      assert_match(/503/, import.items.sole.status_message)
    end

    should("make the pools of its posts") do
      stub_search("pool:5", [e621_post(30, "test.jpg", pools: [5]), e621_post(20, "test.png", pools: [5])], [])
      stub_request(:get, "https://e621.net/pools/5.json").to_return(body: { id: 5, name: "A Comic", description: "about it", category: "series", is_active: false, post_ids: [99, 30, 20] }.to_json)
      import = run_import("pool:5", import_pools: true)
      pool = Pool.find(ArchiveImportPool.find_by!(e621_id: 5).pool_id)

      assert_nil(import.status_message)
      assert_equal("A_Comic", pool.name)
      assert_not(pool.is_ongoing)
      assert_equal(import.items.order(e621_id: :desc).pluck(:post_id), pool.post_ids)

      pool.update!(post_ids: pool.post_ids.reverse, updater: @user.resolvable)
      run_import("pool:5", import_pools: true)

      assert_equal(import.items.order(e621_id: :desc).pluck(:post_id), pool.reload.post_ids)
      assert_equal(1, ArchiveImportPool.count)
    end

    should("remember the newest post for its subscription") do
      subscription = create(:archive_import_subscription, creator: @user)
      stub_search("fox", [e621_post(30, "test.jpg"), e621_post(20, "test.png")], [])
      import = subscription.check!
      import.process!

      assert_equal(30, subscription.reload.last_e621_id)
      assert_predicate(subscription.last_checked_at, :present?)
    end

    should("not take the name of a pool that's already here") do
      create(:pool, name: "A_Comic")
      stub_search("pool:5", [e621_post(30, "test.jpg", pools: [5])])
      stub_request(:get, "https://e621.net/pools/5.json").to_return(body: { id: 5, name: "A Comic", description: "", category: "series", is_active: true, post_ids: [30] }.to_json)
      run_import("pool:5", import_pools: true)

      assert_equal("A_Comic_(e621_5)", Pool.find(ArchiveImportPool.sole.pool_id).name)
    end
  end
end
