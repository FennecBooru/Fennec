# frozen_string_literal: true

require("test_helper")

class IdempotencyTokenTest < ActiveSupport::TestCase
  context("An idempotency token") do
    setup do
      @user = create(:user)
      @token = create(:idempotency_token, user: @user, resource_type: "Comment")
    end

    should("set an expiry and token on create") do
      assert_in_delta(2.hours.from_now, @token.expires_at, 5)
      assert_equal(64, @token.token.length)
      assert_not(@token.expired?)
    end

    should("not allow unknown resource types") do
      token = build(:idempotency_token, resource_type: "Post")

      assert_not(token.valid?)
      assert_includes(token.errors[:resource_type], "is not included in the list")
    end

    context("consume!") do
      should("mark the token consumed") do
        @token.consume!("Comment")

        assert_not_nil(@token.reload.consumed_at)
      end

      should("not allow consuming twice") do
        @token.consume!("Comment")
        error = assert_raises(IdempotencyToken::Error) { @token.consume!("Comment") }

        assert_equal("idempotency token has already been consumed", error.message)
      end

      should("not allow consuming an expired token") do
        token = create(:expired_idempotency_token, user: @user, resource_type: "Comment")
        error = assert_raises(IdempotencyToken::Error) { token.consume!("Comment") }

        assert_equal("idempotency token is expired", error.message)
        assert_nil(token.reload.consumed_at)
      end

      should("not allow consuming for another resource type") do
        error = assert_raises(IdempotencyToken::Error) { @token.consume!("PrivateMessage") }

        assert_equal("idempotency token was not issued for this resource type", error.message)
        assert_nil(@token.reload.consumed_at)
      end
    end

    context("scopes") do
      setup do
        @expired = create(:expired_idempotency_token, user: @user, resource_type: "Comment")
        @used = create(:idempotency_token, user: @user, resource_type: "Comment", consumed_at: Time.current)
      end

      should("work") do
        assert_equal([@token], IdempotencyToken.available.to_a)
        assert_equal([@expired], IdempotencyToken.expired.to_a)
        assert_equal([@used], IdempotencyToken.used.to_a)
      end
    end

    context("prune!") do
      should("only remove tokens that expired over a day ago") do
        old = create(:idempotency_token, user: @user, resource_type: "Comment", expires_at: 2.days.ago)
        recent = create(:expired_idempotency_token, user: @user, resource_type: "Comment")
        IdempotencyToken.prune!

        assert_not(IdempotencyToken.exists?(old.id))
        assert(IdempotencyToken.exists?(recent.id))
        assert(IdempotencyToken.exists?(@token.id))
      end
    end
  end
end
