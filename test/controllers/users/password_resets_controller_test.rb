# frozen_string_literal: true

require("test_helper")

module Users
  class PasswordResetsControllerTest < ActionDispatch::IntegrationTest
    context("A password resets controller") do
      setup do
        @user = create(:user, email: "abc@com.net")
        ActionMailer::Base.delivery_method = :test
        ActionMailer::Base.deliveries.clear
      end

      should("render the new page") do
        get(new_users_password_reset_path)

        assert_response(:success)
      end

      context("create action") do
        context("given invalid parameters") do
          setup do
            post(users_password_reset_path, params: { nonce: { email: "" } })
          end

          should("not create a new nonce") do
            assert_equal(0, UserPasswordResetNonce.count)
          end

          should("redirect to the new page") do
            assert_redirected_to(new_users_password_reset_path)
          end

          should("not deliver an email") do
            assert_equal(0, ActionMailer::Base.deliveries.size)
          end
        end

        context("given valid parameters") do
          setup do
            post(users_password_reset_path, params: { email: @user.email })
          end

          should("create a new nonce") do
            assert_equal(1, UserPasswordResetNonce.where(user: @user).count)
          end

          should("redirect to the new page") do
            assert_redirected_to(new_users_password_reset_path)
          end

          should("deliver an email to the supplied email address") do
            assert_equal(1, ActionMailer::Base.deliveries.size)
          end

          should("create a user event") do
            assert_predicate(@user.user_events.password_reset, :exists?)
          end
        end

        should("only send 3 emails an hour to one address") do
          4.times { |i| post(users_password_reset_path, params: { email: @user.email }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" }) }

          assert_equal(3, UserPasswordResetNonce.where(user: @user).count)
          assert_redirected_to(new_users_password_reset_path)
          assert_equal(RecoveryRequestGuard::GENERIC_NOTICE, flash[:notice])
        end

        should("only allow 5 requests an hour from one ip") do
          5.times { |i| post(users_password_reset_path, params: { email: "other#{i}@example.com" }) }
          post(users_password_reset_path, params: { email: @user.email })

          assert_equal(0, UserPasswordResetNonce.count)
          assert_equal("Too many requests. Try again later.", flash[:notice])
        end

        context("with turnstile enabled") do
          setup do
            Turnstile.stubs(:enabled?).returns(true)
          end

          should("show the captcha") do
            get(new_users_password_reset_path)

            assert_select(".cf-turnstile[data-action=password_reset]")
          end

          should("require the captcha") do
            post(users_password_reset_path, params: { email: @user.email })

            assert_equal(0, UserPasswordResetNonce.count)
            assert_equal("Captcha verification failed, please try again", flash[:notice])
          end
        end
      end

      context("edit action") do
        context("with invalid parameters") do
          setup do
            get(edit_users_password_reset_path, params: { email: "a@b.c" })
          end

          should("succeed silently") do
            assert_response(:success)
          end
        end

        context("with valid parameters") do
          setup do
            @user = create(:user)
            @nonce = create(:user_password_reset_nonce, user: @user)
            ActionMailer::Base.deliveries.clear
            get(edit_users_password_reset_path, params: { uid: @user.id, key: @nonce.key })
          end

          should("succeed") do
            assert_response(:success)
          end
        end
      end

      context("update action") do
        context("with valid parameters") do
          setup do
            @user = create(:user)
            @nonce = create(:user_password_reset_nonce, user: @user)
            ActionMailer::Base.deliveries.clear
            @old_password = @user.bcrypt_password_hash
            put(users_password_reset_path, params: { uid: @user.id.to_s, key: @nonce.key, password: "password123", password_confirm: "password123" })
          end

          should("succeed") do
            assert_redirected_to(new_users_password_reset_path)
          end

          should("change the password") do
            @user.reload

            assert_not_equal(@old_password, @user.bcrypt_password_hash)
          end

          should("delete the nonce") do
            assert_equal(0, UserPasswordResetNonce.count)
          end
        end

        context("with an invalid password") do
          setup do
            @user = create(:user)
            @nonce = create(:user_password_reset_nonce, user: @user)
            @old_password = @user.bcrypt_password_hash
          end

          should("reject a short password") do
            put(users_password_reset_path, params: { uid: @user.id.to_s, key: @nonce.key, password: "abc", password_confirm: "abc" })

            assert_response(:unprocessable_content)
            assert_equal(@old_password, @user.reload.bcrypt_password_hash)
            assert_predicate(UserPasswordResetNonce.where(id: @nonce.id), :exists?)
          end

          should("reject a blank password") do
            put(users_password_reset_path, params: { uid: @user.id.to_s, key: @nonce.key, password: "", password_confirm: "" })

            assert_response(:unprocessable_content)
            assert_equal(@old_password, @user.reload.bcrypt_password_hash)
          end

          should("reject passwords that don't match") do
            put(users_password_reset_path, params: { uid: @user.id.to_s, key: @nonce.key, password: "password123", password_confirm: "password124" })

            assert_response(:unprocessable_content)
            assert_equal(@old_password, @user.reload.bcrypt_password_hash)
          end
        end

        should("remove the user's other reset links") do
          user = create(:user)
          nonce = create(:user_password_reset_nonce, user: user)
          other = create(:user_password_reset_nonce, user: user)
          put(users_password_reset_path, params: { uid: user.id.to_s, key: nonce.key, password: "password123", password_confirm: "password123" })

          assert_not(UserPasswordResetNonce.exists?(other.id))
        end
      end
    end
  end
end
