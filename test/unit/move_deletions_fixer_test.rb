# frozen_string_literal: true

require("test_helper")
require(Rails.root.join("db/migrate/20261213122415_drop_is_deletion_from_post_flags.rb"))

class MoveDeletionsFixerTest < ActiveSupport::TestCase
  setup do
    run_migration(:down)
    @janitor = create(:janitor_user)
    @admin = create(:admin_user)
  end

  teardown { PostFlag.reset_column_information }

  def run_migration(direction)
    capture_io { DropIsDeletionFromPostFlags.new.migrate(direction) }
    PostFlag.reset_column_information
  end

  def create_old_deletion(post, reason, time)
    flag = PostFlag.new(post: post, creator: @janitor, reason: reason, is_deletion: true, created_at: time, updated_at: time)
    flag.save!(validate: false)
    flag
  end

  def run_fixer
    capture_io { load(Rails.root.join("db/fixes/256_move_deletions_out_of_flags.rb")) }
  end

  should("copy deletions") do
    deleted = create(:post, is_deleted: true)
    undeleted = create(:post)
    first = create_old_deletion(deleted, "first", 5.days.ago)
    travel_to(4.days.ago) { PostEvent.add!(deleted.id, @admin, :undeleted) }
    second = create_old_deletion(deleted, "second", 3.days.ago)
    third = create_old_deletion(undeleted, "", 2.days.ago)
    # more than one, since it can be run again
    2.times { run_fixer }

    assert_equal([[first.id, "first", true, @admin.id], [second.id, "second", false, nil]], deleted.deletions.order(:id).pluck(:source_post_flag_id, :reason, :is_undeleted, :undeleter_id))
    assert_equal([[third.id, "Unknown", true, nil]], undeleted.deletions.pluck(:source_post_flag_id, :reason, :is_undeleted, :undeleter_id))
    assert_equal("second", deleted.current_deletion.reason)
    assert_equal(0, @janitor.reload.post_flag_count)
  end

  should("pick up changes made by old servers") do
    post = create(:post, is_deleted: true)
    create_old_deletion(post, "first", 3.days.ago)
    run_fixer
    create_old_deletion(post, "second", 1.day.ago)
    run_fixer

    assert_equal("second", post.current_deletion.reason)
    post.update_column(:is_deleted, false)
    run_fixer

    assert_nil(post.current_deletion)
  end

  should("resolve flags that were removed") do
    removed = create(:post_flag)
    removed.post.update_column(:is_flagged, false)
    open = create(:post_flag)
    run_fixer

    assert_predicate(removed.reload, :is_resolved?)
    assert_not(open.reload.is_resolved?)
  end

  should("only drop the column once every deletion is copied") do
    flag = create(:post_flag)
    old = create_old_deletion(flag.post, "test", 1.day.ago)
    error = assert_raises(RuntimeError) { run_migration(:up) }

    assert_match(/run fixes:run\[256\] again/, error.message)
    run_fixer
    run_migration(:up)

    assert_not_includes(PostFlag.column_names, "is_deletion")
    assert_equal([flag.id], PostFlag.where(post_id: flag.post_id).ids)
    assert_equal([old.id], flag.post.deletions.pluck(:source_post_flag_id))
    # there's nothing left for it to do
    run_fixer
  end

  should("not drop the column without the fixer") do
    ApplicationRecord.connection.execute("DELETE FROM fixes WHERE id = 256")

    assert_raises(YiffSpace::Fixers::RequiresFix::FixRequired) { run_migration(:up) }
  end
end
