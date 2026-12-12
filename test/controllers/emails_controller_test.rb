# frozen_string_literal: true

require("test_helper")

class EmailsControllerTest < ActionDispatch::IntegrationTest
  include(UsersHelper)

  context("The emails controller") do
    setup do
      @user = create(:user, email_verified: false)
    end

    context("activate_user action") do
      setup do
        @user.send_email_confirmation
      end

      should("work") do
        assert_difference("UserEvent.count", 2) do
          get_auth(activate_user_email_path(sig: email_activation_sig(@user)), @user)

          assert_redirected_to(home_users_path)
        end
        assert_predicate(@user.user_events.email_verify, :exists?)
        assert_predicate(@user.reload, :is_verified?)
        assert_nil(@user.email_verification_key)
      end

      should("reject links that only carry the user id") do
        get_auth(activate_user_email_path(sig: email_sig(@user, :activate, 48.hours)), @user)

        assert_response(:forbidden)
        assert_not_predicate(@user.reload, :is_verified?)
      end

      should("reject links with the wrong key") do
        sig = EmailLinkValidator.generate([@user.id, "wrong"], :activate, 48.hours)
        get_auth(activate_user_email_path(sig: sig), @user)

        assert_response(:forbidden)
        assert_not_predicate(@user.reload, :is_verified?)
      end

      should("reject links from an earlier email") do
        sig = email_activation_sig(@user)
        @user.send_email_confirmation
        get_auth(activate_user_email_path(sig: sig), @user)

        assert_response(:forbidden)
        assert_not_predicate(@user.reload, :is_verified?)
      end

      should("reject links sent before the email changed") do
        sig = email_activation_sig(@user)
        @user.update!(email: "new@example.com")
        get_auth(activate_user_email_path(sig: sig), @user)

        assert_response(:forbidden)
        assert_not_predicate(@user.reload, :is_verified?)
      end

      should("reject links once the user was marked unverified") do
        sig = email_activation_sig(@user)
        @user.mark_verified!(@user)
        @user.mark_unverified!(@user)
        get_auth(activate_user_email_path(sig: sig), @user)

        assert_response(:forbidden)
        assert_not_predicate(@user.reload, :is_verified?)
      end
    end

    context("resend_confirmation action") do
      should("send a link with a new key") do
        @user.send_email_confirmation
        old_key = @user.email_verification_key

        assert_emails(1) do
          get_auth(resend_confirmation_email_path, @user)
        end
        assert_redirected_to(home_users_path)
        assert_not_equal(old_key, @user.reload.email_verification_key)
        sig = ActionMailer::Base.deliveries.last.body.encoded[/sig=([^"&]+)/, 1]

        assert_equal([@user.id, @user.email_verification_key], EmailLinkValidator.validate(CGI.unescape(sig), :activate))
      end
    end
  end
end
