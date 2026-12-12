# frozen_string_literal: true

require("test_helper")

module Users
  class LoginRemindersControllerTest < ActionDispatch::IntegrationTest
    context("A login reminder controller") do
      setup do
        @user = create(:user)
        @blank_email_user = create(:user, email: "")
        ActionMailer::Base.delivery_method = :test
        ActionMailer::Base.deliveries.clear
      end

      should("render the new page") do
        get(new_users_login_reminder_path)

        assert_response(:success)
      end

      should("deliver an email with the login to the user") do
        post(users_login_reminder_path, params: { user: { email: @user.email } })

        assert_equal(1, ActionMailer::Base.deliveries.size)
      end

      should("share the hourly limit for an address with password resets") do
        3.times { |i| post(users_password_reset_path, params: { email: @user.email }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" }) }
        ActionMailer::Base.deliveries.clear
        post(users_login_reminder_path, params: { user: { email: @user.email } })

        assert_equal(0, ActionMailer::Base.deliveries.size)
        assert_equal(RecoveryRequestGuard::GENERIC_NOTICE, flash[:notice])
      end

      context("for a user with a blank email") do
        should("fail") do
          post(users_login_reminder_path, params: { user: { email: "" } })
          @blank_email_user.reload

          assert_in_delta(@blank_email_user.created_at.to_i, @blank_email_user.updated_at.to_i, 1)
          assert_equal(0, ActionMailer::Base.deliveries.size)
        end
      end
    end
  end
end
