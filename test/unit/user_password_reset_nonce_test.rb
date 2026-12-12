# frozen_string_literal: true

require("test_helper")

class UserPasswordResetNonceTest < ActiveSupport::TestCase
  context("Creating a new nonce") do
    setup do
      @user = create(:user)
      @nonce = create(:user_password_reset_nonce, user: @user)
    end

    should("validate") do
      assert_equal([], @nonce.errors.full_messages)
    end

    should("populate the key with a random string") do
      assert_equal(24, @nonce.key.size)
    end

    should("reset the password when reset") do
      assert(@nonce.reset_user!("password123", "password123"))
      assert_not_nil(User.authenticate(@user.name, "password123"))
    end

    should("not reset to an invalid password") do
      assert_not(@nonce.reset_user!("abc", "abc"))
      assert_not_empty(@nonce.errors.full_messages)
    end

    should("be removed when the password changes") do
      @user.update!(old_password: "password", password: "password123", password_confirmation: "password123")

      assert_not(UserPasswordResetNonce.exists?(@nonce.id))
    end

    should("be removed when the email changes") do
      @user.update!(email: "new@example.com")

      assert_not(UserPasswordResetNonce.exists?(@nonce.id))
    end
  end
end
