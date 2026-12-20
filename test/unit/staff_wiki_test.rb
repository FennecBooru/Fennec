# frozen_string_literal: true

require("test_helper")

class StaffWikiTest < ActiveSupport::TestCase
  context("A staff wiki page") do
    setup do
      @user = create(:janitor_user)
      @staff_wiki = create(:staff_wiki, creator: @user, title: "Some Title")
    end

    should("create versions") do
      @staff_wiki.update_with!(@user, body: "new body", edit_reason: "reason")

      assert_equal(["body", "new body"], @staff_wiki.versions.pluck(:body))
      assert_equal("reason", @staff_wiki.versions.last.reason)
    end

    should("not create a version for claiming") do
      @staff_wiki.update_columns(claimant_id: @user.id)

      assert_equal(1, @staff_wiki.versions.count)
    end

    should("have unique titles ignoring case") do
      staff_wiki = build(:staff_wiki, title: "some title")

      assert_not(staff_wiki.valid?)
    end

    should("add a reference when created for something") do
      user = create(:user)
      staff_wiki = create(:staff_wiki, related_type: "user", related_id: user.id)

      assert_equal([user], staff_wiki.references.map(&:related))
      assert_equal([staff_wiki], StaffWiki.referencing(user).to_a)
    end

    should("find related pages") do
      user = create(:user)
      @staff_wiki.references.create!(related: user)
      other = create(:staff_wiki)
      other.references.create!(related: user)
      create(:staff_wiki)

      assert_equal([other], @staff_wiki.related_pages.to_a)
    end

    should("revert") do
      @staff_wiki.update_with!(@user, body: "new body")
      @staff_wiki.revert_to!(@staff_wiki.versions.first, @user)

      assert_equal("body", @staff_wiki.reload.body)
    end

    should("log being deleted") do
      admin = create(:admin_user)
      @staff_wiki.destroy_with(admin)

      log = StaffAuditLog.last

      assert_equal(["staff_wiki_destroy", admin.id, "Some Title"], [log.action, log.user_id, log.title])
    end
  end

  context("A staff wiki reference") do
    setup do
      @staff_wiki = create(:staff_wiki)
    end

    should("only be to the allowed types") do
      ref = @staff_wiki.references.create(related_type: "Post", related_id: create(:post).id)

      assert_includes(ref.errors.full_messages, "Related type is not included in the list")
    end

    should("need what it references to exist") do
      ref = @staff_wiki.references.create(related_type: "User", related_id: 0)

      assert_not(ref.persisted?)
    end

    should("not be added twice") do
      user = create(:user)
      @staff_wiki.references.create!(related: user)
      ref = @staff_wiki.references.create(related: user)

      assert_includes(ref.errors.full_messages, "Related is already referenced")
    end

    should("not be to the page itself") do
      ref = @staff_wiki.references.create(related: @staff_wiki)

      assert_includes(ref.errors.full_messages, "A page can't reference itself")
    end
  end
end
