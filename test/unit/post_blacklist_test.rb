# frozen_string_literal: true

require("test_helper")

class PostBlacklistTest < ActiveSupport::TestCase
  def matches(text, post = @post, user: @user)
    PostBlacklist.new(text, user).matches(post)
  end

  context("A post blacklist") do
    setup do
      @user = create(:user)
      @uploader = create(:user, name: "someuploader")
      @post = create(:post, tag_string: "fox solo male_focus", rating: "e", uploader: @uploader, score: 5)
      @other = create(:post, tag_string: "wolf duo", rating: "s")
    end

    should("match tags") do
      assert_equal([0, 2], matches("fox\nwolf\nsolo male_focus"))
      assert_equal([1], matches("fox\nwolf", @other))
      assert_equal([], matches("fox wolf"))
    end

    should("skip comments and blank lines") do
      blacklist = PostBlacklist.new("# comment\n\nFox # inline\n  wolf  ", @user)

      assert_equal(%w[fox wolf], blacklist.lines.map(&:text))
      assert_equal([0], blacklist.matches(@post))
    end

    should("handle negated and optional tokens") do
      assert_equal([0], matches("fox -wolf"))
      assert_equal([], matches("fox -solo"))
      assert_equal([0], matches("~wolf ~fox"))
      assert_equal([], matches("solo ~wolf ~duo"))
      assert_equal([0], matches("-wolf"))
    end

    should("match wildcards as whole tags") do
      assert_equal([0], matches("male_*"))
      assert_equal([], matches("ale_*"))
      assert_equal([0, 1, 2], matches("m*_focus\n*_focus\nsolo male*"))
      assert_equal([0], matches("-fem*"))
      assert_equal([], matches("-male*"))
    end

    should("match metatags") do
      assert_equal([0], matches("rating:e"))
      assert_equal([0], matches("rating:explicit"))
      assert_equal([], matches("rating:s"))
      assert_equal([0], matches("score:>4"))
      assert_equal([], matches("score:<5"))
      assert_equal([0], matches("score:3..10"))
      assert_equal([0], matches("score:5.."))
      assert_equal([0], matches("tagcount:#{@post.tag_array.size}"))
      assert_equal([0], matches("id:#{@post.id}"))
      assert_equal([0], matches("type:#{@post.file_ext}"))
      assert_equal([0], matches("uploader:SomeUploader"))
      assert_equal([0], matches("uploader:!#{@uploader.id}"))
      assert_equal([0], matches("uploaderid:#{@uploader.id}"))
      assert_equal([], matches("uploader:someone_else"))
      assert_equal([0], matches("-status:deleted"))
    end

    should("match the user's favorites and votes") do
      assert_equal([], matches("fav:me"))
      @post.update_columns(fav_string: "fav:#{@user.id}")

      assert_equal([0], matches("fav:me"))

      @post.update_columns(vote_string: "down:#{@user.id}")

      assert_equal([0, 1], matches("votedown:me\nvoted:me\nvoteup:me"))
    end

    should("fudge filesize equality") do
      size = @post.file_size

      assert_equal([0], matches("filesize:#{(size * 1.02).to_i}"))
      assert_equal([], matches("filesize:#{size * 2}"))
    end

    should("use the disabled cookie") do
      blacklist = PostBlacklist.new("fox\nsolo", @user)
      keys = blacklist.lines.map(&:key)

      assert(blacklist.hidden?(@post))
      assert_equal(%w[filter-matches blacklisted], blacklist.thumbnail_classes(@post))

      blacklist = PostBlacklist.new("fox\nsolo", @user, disabled: keys.join("."))

      assert_not(blacklist.hidden?(@post))
      assert_equal(%w[filter-matches], blacklist.thumbnail_classes(@post))
      assert_equal("0 1", blacklist.data_attribute(@post))

      blacklist = PostBlacklist.new("fox\nwolf", @user, disabled: "!#{PostBlacklist.new('wolf', @user).lines.first.key}")

      assert_not(blacklist.hidden?(@post))
      assert(blacklist.hidden?(@other))
    end

    should("use the anonymous cookie") do
      PostBlacklist.store_cookies({ PostBlacklist::ANONYMOUS_COOKIE => "wolf" })

      assert_equal(%w[wolf], PostBlacklist.current(User.anonymous).lines.map(&:text))
      assert_equal(%w[fox], PostBlacklist.current(create(:user, blacklisted_tags: "fox")).lines.map(&:text))
    end
  end
end
