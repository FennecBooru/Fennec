# frozen_string_literal: true

require("test_helper")

class PostDeletionTest < ActiveSupport::TestCase
  setup do
    @janitor = create(:janitor_user)
    @admin = create(:admin_user)
    @post = create(:post)
  end

  should("be created when a post is deleted") do
    assert(@post.delete!(@janitor, "test"))
    deletion = @post.current_deletion

    assert_equal("test", deletion.reason)
    assert_equal(@janitor, deletion.deleter)
    assert_equal(["Del Reason: test"], @post.moderation_details)
  end

  should("be marked when a post is undeleted") do
    @post.delete!(@janitor, "first")
    @post.undelete!(@admin)
    deletion = @post.deletions.sole

    assert_nil(@post.current_deletion)
    assert_predicate(deletion, :is_undeleted?)
    assert_equal(@admin, deletion.undeleter)
    assert_not_nil(deletion.undeleted_at)
    @post.delete!(@janitor, "second")

    assert_equal("second", @post.current_deletion.reason)
    assert_equal(2, @post.deletions.count)
  end

  should("not delete a post twice") do
    stale = Post.find(@post.id)
    @post.delete!(@janitor, "test")

    [@post, stale].each do |post|
      assert_no_difference(%w[PostDeletion.count PostEvent.count]) do
        assert_not(post.delete!(@admin, "again", force: true))
      end
      assert_equal(["Post is already deleted"], post.errors.full_messages)
    end
    assert_equal(1, User.find(@post.uploader_id).post_deleted_count)
  end

  should("need a reason") do
    assert_not(@post.delete!(@janitor, ""))
    assert_predicate(@post.errors, :any?)
    assert_not(@post.reload.is_deleted?)
  end

  should("undelete posts without one") do
    @post.update_column(:is_deleted, true)
    @post.undelete!(@admin)

    assert_not(@post.reload.is_deleted?)
  end

  should("be used for the notification") do
    @post.delete!(@janitor, "test")

    assert_equal("Your post ##{@post.id} was deleted: test", @post.uploader.notifications.post_delete.last.message)
  end

  context("searching") do
    setup { reset_post_index }

    should("find deleted posts") do
      @post.delete!(@janitor, "Some Reason")
      create(:post)

      ["deletedby:#{@janitor.name}", "delreason:some*"].each do |query|
        assert_equal([@post.id], Post.tag_match(query, User.anonymous).pluck(:id), query)
        with_sql_search { assert_equal([@post.id], Post.tag_match(query, User.anonymous).pluck(:id), "#{query} (sql)") }
      end
      @post.undelete!(@admin)

      ["deletedby:#{@janitor.name}", "delreason:some*"].each do |query|
        assert_empty(Post.tag_match(query, User.anonymous).pluck(:id), query)
        with_sql_search { assert_empty(Post.tag_match(query, User.anonymous).pluck(:id), "#{query} (sql)") }
      end
    end
  end
end
