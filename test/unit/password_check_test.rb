# frozen_string_literal: true

require("test_helper")

class PasswordCheckTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
  end

  should("accept the correct password") do
    assert_nil(PasswordCheck.error_for(@user, "password"))
  end

  should("reject incorrect and missing passwords") do
    assert_equal("Password is incorrect", PasswordCheck.error_for(@user, "wrong"))
    assert_equal("Password is incorrect", PasswordCheck.error_for(@user, nil))
  end

  should("start over after a correct password") do
    9.times { PasswordCheck.error_for(@user, "wrong") }

    assert_nil(PasswordCheck.error_for(@user, "password"))
    assert_equal("Password is incorrect", PasswordCheck.error_for(@user, "wrong"))
    assert_nil(PasswordCheck.error_for(@user, "password"))
  end

  should("limit failed attempts per account") do
    10.times { PasswordCheck.error_for(@user, "wrong") }

    assert_match(/Too many failed attempts/, PasswordCheck.error_for(@user, "password"))
    assert_nil(PasswordCheck.error_for(create(:user), "password"))
  end
end
