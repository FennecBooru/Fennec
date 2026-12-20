# frozen_string_literal: true

require("test_helper")

class PostMetatagTest < ActiveSupport::TestCase
  setup do
    @definitions = PostMetatag.definitions
    PostMetatag.define("desclength", type: :integer, sql: "length(posts.description)")
    PostMetatag.define("halfscore", type: :float, sql: "posts.score / 2.0")
    PostMetatag.define("wordy", type: :boolean, sql: "length(posts.description) > 5")
    PostMetatag.define("firstword", type: :keyword, sql: "NULLIF(split_part(posts.description, ' ', 1), '')", order: false)
  end

  teardown do
    PostMetatag.definitions = @definitions
  end

  context("Searching") do
    setup do
      reset_post_index
      @user = create(:user, created_at: 2.weeks.ago)
      @post1 = create(:post, description: "Some long text", score: 3)
      @post2 = create(:post, description: "Abc", score: 5)
      @post3 = create(:post, description: "", score: 0)
    end

    should("work the same with opensearch and sql") do
      {
        "desclength:3"                 => [@post2],
        "desclength:>3"                => [@post1],
        "-desclength:3"                => [@post3, @post1],
        "~desclength:3 ~desclength:14" => [@post2, @post1],
        "halfscore:1.5"                => [@post1],
        "halfscore:1..3"               => [@post2, @post1],
        "wordy:true"                   => [@post1],
        "wordy:false"                  => [@post3, @post2],
        "-wordy:true"                  => [@post3, @post2],
        "firstword:some"               => [@post1],
        "FIRSTWORD:SOME"               => [@post1],
        "firstword:a*"                 => [@post2],
        "firstword:none"               => [@post3],
        "firstword:any"                => [@post2, @post1],
        "(desclength:3 wordy:false)"   => [@post2],
        "-(desclength:3 wordy:false)"  => [@post3, @post1],
        "order:desclength"             => [@post1, @post2, @post3],
        "order:desclength_desc"        => [@post1, @post2, @post3],
        "order:halfscore_asc"          => [@post3, @post1, @post2],
        "order:firstword"              => [@post3, @post2, @post1],
      }.each do |query, posts|
        assert_equal(posts.map(&:id), Post.tag_match(query, @user).limit(10).map(&:id), query)
        assert_equal(posts.map(&:id), with_sql_search { Post.tag_match(query, @user).limit(10).map(&:id) }, "#{query} with sql")
      end
      assert_equal([@post1.id], Post.tag_match_sql("desclength:>3", @user).pluck(:id))
      assert_equal([@post1.id, @post3.id], Post.tag_match_sql("-desclength:3", @user).pluck(:id).sort)
    end

    should("be indexed the same one by one and in bulk") do
      single = Post.document_store.client.get(index: Post.document_store.index_name, id: @post1.id)["_source"]["plugin_metatags"]
      Reports.stubs(:get_views_for_posts).returns({})
      Post.document_store.import
      bulk = Post.document_store.client.get(index: Post.document_store.index_name, id: @post1.id)["_source"]["plugin_metatags"]

      assert_equal({ "desclength" => 14, "halfscore" => 1.5, "wordy" => true, "firstword" => "some" }, single.except("examplestars", "examplestarred"))
      assert_equal(single, bulk)
    end
  end

  should("be treated like the built in metatags") do
    assert_includes(TagQuery.metatags, "desclength")
    assert_includes(TagQuery.order_metatags, "desclength_asc")
    assert_not_includes(TagQuery.order_metatags, "firstword")
    assert(TagQuery.has_any_metatag?("desclength:5"))
    assert_not(build(:tag, name: "desclength:5").valid?)
    assert_equal(:range, PostSearch::Fields.find(:desclength).type)
    assert_not(build(:tag_category, name: "wordy").valid?)
  end

  should("be ignored when its feature is disabled") do
    Feature.stubs(:disabled).returns([])
    Feature.stubs(:disabled).with(:metatags).returns(%w[desclength order:desclength])
    user = create(:user)

    assert_equal(TagQuery.new("", user).q, TagQuery.new("desclength:5 order:desclength", user).q)
    assert_nil(PostSearch::Fields.find(:desclength))
  end

  should("not replace existing metatags") do
    %w[desclength score order portrait].each do |name|
      assert_raises(ArgumentError, name) { PostMetatag.define(name, type: :integer, sql: "1") }
    end
    assert_raises(ArgumentError) { PostMetatag.define("bad:name", type: :integer, sql: "1") }
    assert_raises(ArgumentError) { PostMetatag.define("other", type: :date, sql: "1") }
  end
end
