# frozen_string_literal: true

require("test_helper")

module Users
  class EmailChangesControllerTest < ActionDispatch::IntegrationTest
    context("in all cases") do
      setup do
        stub_admin_config(:enable_email_verification, true)
        @user = create(:user, email: "bob@ogres.net")
      end

      context("new action") do
        should("render") do
          get_auth(new_users_email_change_path, @user)

          assert_response(:success)
        end

        should("require a login") do
          get(new_users_email_change_path)

          assert_redirected_to(new_session_path(url: new_users_email_change_path))
        end

        should("require a recent login") do
          get_auth(new_users_email_change_path, @user)
          travel_to(2.hours.from_now) do
            get(new_users_email_change_path)
          end

          assert_redirected_to(confirm_password_session_path(url: new_users_email_change_path))
        end
      end

      context("create action") do
        context("with the correct password") do
          should("work") do
            post_auth(users_email_change_path, @user, params: { email_change: { password: "password", email: "abc@ogres.net" } })

            assert_redirected_to(home_users_path)
            @user.reload

            assert_equal("abc@ogres.net", @user.email)
            assert_predicate(@user.user_events.email_change, :exists?)
          end

          should("send an activation link for the new address only") do
            @user.send_email_confirmation
            old_key = @user.email_verification_key
            post_auth(users_email_change_path, @user, params: { email_change: { password: "password", email: "abc@ogres.net" } })

            assert_not_nil(@user.reload.email_verification_key)
            assert_not_equal(old_key, @user.email_verification_key)
            assert_equal(["abc@ogres.net"], ActionMailer::Base.deliveries.last.to)
          end

          should("notify the old address") do
            perform_enqueued_jobs(only: ActionMailer::MailDeliveryJob) do
              post_auth(users_email_change_path, @user, params: { email_change: { password: "password", email: "abc@ogres.net" } })
            end
            mail = ActionMailer::Base.deliveries.find { |m| m.to == ["bob@ogres.net"] }

            assert_not_nil(mail)
            assert_no_match(/abc@ogres\.net/, mail.body.to_s)
          end
        end

        context("with the incorrect password") do
          should("not work") do
            post_auth(users_email_change_path, @user, params: { email_change: { password: "passwordx", email: "abc@ogres.net" } })
            @user.reload

            assert_equal("bob@ogres.net", @user.email)
          end

          should("not notify the old address") do
            assert_no_enqueued_jobs(only: ActionMailer::MailDeliveryJob) do
              post_auth(users_email_change_path, @user, params: { email_change: { password: "passwordx", email: "abc@ogres.net" } })
            end
          end

          should("reject the correct password after too many failed attempts") do
            10.times { UserEmailChange.new(@user, "abc@ogres.net", "passwordx").process }
            post_auth(users_email_change_path, @user, params: { email_change: { password: "password", email: "abc@ogres.net" } })

            assert_match(/Too many failed attempts/, flash[:notice])
            assert_equal("bob@ogres.net", @user.reload.email)
          end
        end

        should("return a 400 without the params") do
          [{}, { email_change: "x" }].each do |params|
            post_auth(users_email_change_path, @user, params: params)

            assert_response(:bad_request)
          end
        end

        should("not work with an invalid email") do
          post_auth(users_email_change_path, @user, params: { email_change: { password: "password", email: "" } })
          @user.reload

          assert_not_equal("", @user.email)
          assert_match(/Email can't be blank/, flash[:notice])
        end

        should("work with a valid email when the users current email is invalid") do
          @user = create(:user, email: "")
          post_auth(users_email_change_path, @user, params: { email_change: { password: "password", email: "abc@ogres.net" } })
          @user.reload

          assert_equal("abc@ogres.net", @user.email)
          assert_predicate(@user.user_events.email_change, :exists?)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::REJECTED).post(users_email_change_path).params({ email_change: { password: "password", email: "abc@ogres.net" } }).success(:redirect)
          end
        end
      end
    end
  end
end
