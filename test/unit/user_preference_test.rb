# frozen_string_literal: true

require("test_helper")

class UserPreferenceTest < ActiveSupport::TestCase
  setup do
    @all = UserPreference.all
    @admin = create(:admin_user)
    @user = create(:user, created_at: 2.weeks.ago, no_flagging: true, can_approve_posts: true, style_usernames: true)
  end

  teardown { UserPreference.all = @all }

  should("need an unused name and bit") do
    { "no_flagging": /already exists/, "Bad Name": /Invalid/, "a-b": /Invalid/ }.each do |name, message|
      error = assert_raises(ArgumentError) { UserPreference.define(name) }

      assert_match(message, error.message)
    end
    assert_raises(ArgumentError) { UserPreference.find(:nonexistent) }
    assert_equal(@all, UserPreference.all)
  end

  should("only store the true ones") do
    assert_equal({ "no_flagging" => true, "can_approve_posts" => true, "style_usernames" => true }, @user.reload.preferences.slice("no_flagging", "can_approve_posts", "style_usernames"))
    assert_not_includes(@user.preferences.values, false)
    @user.update!(no_flagging: "0", hide_comments: "1")

    assert_not(@user.reload.no_flagging?)
    assert_predicate(@user, :hide_comments?)
    assert_not(@user.preferences.key?("no_flagging"))
  end

  should("be searchable") do
    other = create(:user)

    assert_includes(User.no_flagging.ids, @user.id)
    assert_not_includes(User.no_flagging.ids, other.id)
    assert_includes(User.without_preference(:no_flagging).ids, other.id)
    assert_not_includes(User.without_preference(:no_flagging).ids, @user.id)
  end

  should("log staff changes") do
    UserAdminEdit.new(@user, @admin, "127.0.0.1", no_flagging: false, can_approve_posts: true).apply!

    log = ModAction.where(action: "user_flags_change").last

    assert_equal(["flagging ban"], log.removed)
    assert_empty(log.added)
  end

  should("only be editable by the right staff") do
    owner = create(:owner_user)

    assert_not_includes(Admin::UserPolicy.new(@admin, @user).permitted_attributes, :can_manage_aibur)
    assert_includes(Admin::UserPolicy.new(owner, @user).permitted_attributes, :can_manage_aibur)
    assert_includes(Admin::UserPolicy.new(@admin, @user).permitted_attributes, :no_flagging)
    assert_not_includes(UserPolicy.new(@user, @user).permitted_attributes, :no_flagging)
    assert_includes(UserPolicy.new(@user, @user).permitted_attributes, :style_usernames)
  end

  should("be handled when the user is banned or deleted") do
    create(:ban, user: @user, creator: @admin)

    assert_predicate(@user.reload, :no_flagging?)
    assert_not(@user.can_approve_posts?)
    assert_predicate(@user, :style_usernames?)

    UserDeletion.new(@user, nil, nil, deleter: @admin).delete!

    assert_equal({ "no_flagging" => true, "enable_privacy_mode" => true }, @user.reload.preferences)
  end
end
