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
    { [:no_flagging, 50] => /already exists/, [:test_preference, 13] => /already used by no_flagging/, [:test_preference, 63] => /have to be in/, [:test_preference, -1] => /have to be in/ }.each do |args, message|
      error = assert_raises(ArgumentError) { UserPreference.define(*args) }

      assert_match(message, error.message)
    end
    assert_raises(ArgumentError) { UserPreference.value(:nonexistent) }
    assert_equal(@all, UserPreference.all)
  end

  should("keep the bits it had before") do
    assert_equal(1 << 13, UserPreference.value(:no_flagging))
    assert_equal(1 << 36, UserPreference.value(:can_manage_oauth_applications))
    assert_equal([@user.id], User.where(id: @user.id).no_flagging.ids)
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

    assert_equal(UserPreference.value(:no_flagging) | UserPreference.value(:enable_privacy_mode), @user.reload.bit_prefs)
  end
end
