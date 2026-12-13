# frozen_string_literal: true

require("test_helper")

class AvoidPostingTest < ActiveSupport::TestCase
  context("An avoid posting entry") do
    setup do
      @owner_user = create(:owner_user)
      @avoid_posting = create(:avoid_posting)
    end

    should("create an artist") do
      assert_difference("Artist.count", 1) do
        create(:avoid_posting)
      end
    end

    should("create a create modaction") do
      assert_difference("ModAction.count", 1) do
        create(:avoid_posting, creator: @owner_user)
      end

      @mod = ModAction.last

      assert_equal("avoid_posting_create", @mod.action)
      assert_equal(@owner_user.id, @mod.creator_id)
    end

    should("create an update modaction") do
      assert_difference("ModAction.count", 1) do
        @avoid_posting.update_with(@owner_user, details: "test")
      end

      @mod = ModAction.last

      assert_equal("avoid_posting_update", @mod.action)
      assert_equal(@owner_user.id, @mod.creator_id)
    end

    should("create a delete modaction") do
      assert_difference("ModAction.count", 1) do
        @avoid_posting.update_with(@owner_user, is_active: false)
      end

      @mod = ModAction.last

      assert_equal("avoid_posting_delete", @mod.action)
      assert_equal(@owner_user.id, @mod.creator_id)
    end

    should("create an undelete modaction") do
      @avoid_posting.update_column(:is_active, false)

      assert_difference("ModAction.count", 1) do
        @avoid_posting.update_with(@owner_user, is_active: true)
      end

      @mod = ModAction.last

      assert_equal("avoid_posting_undelete", @mod.action)
      assert_equal(@owner_user.id, @mod.creator_id)
    end

    should("create a destroy modaction") do
      assert_difference("ModAction.count", 1) do
        @avoid_posting.destroy_with(@owner_user)
      end

      @mod = ModAction.last

      assert_equal("avoid_posting_destroy", @mod.action)
      assert_equal(@owner_user.id, @mod.creator_id)
    end

    should("create a version when updated") do
      assert_difference("AvoidPostingVersion.count", 1) do
        @avoid_posting.update_with(@owner_user, details: "test")
      end

      @apv = AvoidPostingVersion.last

      assert_equal("test", @apv.details)
      assert_equal(@owner_user.id, @apv.updater_id)
    end

    should("only allow the categories in the admin config") do
      entry = build(:avoid_posting, tag: create(:tag))

      assert_not(entry.valid?)
      assert_equal(["Tag must be in the artist or character category"], entry.errors.full_messages)

      stub_admin_config(:avoid_posting_categories, "artist general")

      assert_predicate(entry, :valid?)
    end

    should("follow aliases when given a tag name") do
      tag = create(:character_tag)
      create(:tag_alias, antecedent_name: "aliased_character", consequent_name: tag.name, status: "active")
      entry = AvoidPosting.new(creator: @owner_user, tag_name: "aliased_character")

      assert_equal(tag, entry.tag)
    end

    context("when its tag is moved") do
      setup do
        @entry = create(:character_avoid_posting)
        @old_name = @entry.tag_name
        @mover = TagMover.new(@old_name, "moved_character", user: @owner_user)
        @mover.move!
      end

      should("move to the new tag") do
        assert_equal("moved_character", @entry.reload.tag_name)
      end

      should("move back when undone") do
        TagMover::Undo.new(@mover.undos, user: @owner_user).undo!

        assert_equal(@old_name, @entry.reload.tag_name)
      end
    end

    should("move with its artist when the artist tag is moved") do
      old_name = @avoid_posting.tag_name
      TagMover.new(old_name, "moved_artist", user: @owner_user).move!

      assert_equal("moved_artist", @avoid_posting.reload.tag_name)
      assert_equal("moved_artist", @avoid_posting.artist.name)
    end
  end
end
