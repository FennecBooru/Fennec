# frozen_string_literal: true

require("test_helper")

class UserSessionTest < ActiveSupport::TestCase
  context("A user session") do
    setup do
      @user = create(:user)
    end

    should("authenticate with its secret") do
      record, secret = UserSession.mint!(@user, request: mock_request, remember: false)

      assert_equal(record, UserSession.authenticate(record.id, secret))
      assert_nil(UserSession.authenticate(record.id, "wrong"))
      assert_nil(UserSession.authenticate(record.id, nil))
    end

    should("only count unrevoked, unexpired sessions as active") do
      active = create(:user_session, user: @user)
      revoked = create(:user_session, user: @user, revoked_at: Time.now)
      expired = create(:user_session, user: @user, expires_at: 1.minute.ago)

      assert_equal([active], UserSession.active.to_a)
      assert_not_predicate(revoked, :active?)
      assert_not_predicate(expired, :active?)
    end

    should("revoke the oldest sessions past the cap") do
      oldest = create(:user_session, user: @user, last_seen_at: 1.day.ago)
      create_list(:user_session, UserSession::MAX_ACTIVE - 1, user: @user)
      UserSession.mint!(@user, request: mock_request, remember: false)

      assert_equal("cap", oldest.reload.revoked_reason)
      assert_equal(UserSession::MAX_ACTIVE, @user.user_sessions.active.count)
    end

    should("prune sessions that ended long ago") do
      old_revoked = create(:user_session, user: @user, revoked_at: 2.months.ago)
      old_expired = create(:user_session, user: @user, expires_at: 2.months.ago)
      recent = create(:user_session, user: @user, revoked_at: 1.day.ago)
      active = create(:user_session, user: @user)
      UserSession.prune!

      assert_equal([recent.id, active.id].sort, UserSession.pluck(:id).sort)
      assert_not(UserSession.exists?(old_revoked.id) || UserSession.exists?(old_expired.id))
    end

    should("be revoked when the account is deleted") do
      record = create(:user_session, user: @user)
      UserDeletion.new(@user, nil, nil, deleter: User.system).delete!

      assert_equal("deletion", record.reload.revoked_reason)
    end
  end
end
