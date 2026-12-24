# frozen_string_literal: true

require("test_helper")

module Admin
  class UsersControllerTest < ActionDispatch::IntegrationTest
    context("Admin::UsersController") do
      setup do
        @user = create(:user)
        @admin = create(:owner_user)
      end

      context("edit action") do
        should("render") do
          get_auth(edit_admin_user_path(@user), @admin)

          assert_response(:success)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::ADMIN).get { edit_admin_user_path(@user) }
          end
        end
      end

      context("update action") do
        context("on a basic user") do
          should("fail for moderators") do
            put_auth(admin_user_path(@user), create(:moderator_user), params: { user: { level: User::Levels::TRUSTED } })

            assert_response(:forbidden)
          end

          should("succeed") do
            put_auth(admin_user_path(@user), @admin, params: { user: { level: User::Levels::TRUSTED } })

            assert_redirected_to(user_path(@user))
            @user.reload

            assert_equal(User::Levels::TRUSTED, @user.level)
          end

          should("rename") do
            assert_difference(%w[ModAction.count UserNameChangeRequest.count], 1) do
              put_auth(admin_user_path(@user), @admin, params: { user: { name: "renamed" }, format: :json })

              assert_response(:success)
              assert_equal("renamed", @user.reload.name)
            end
          end
        end

        context("on an user with a blank email") do
          setup do
            @user = create(:user, email: "")
            stub_admin_config(:enable_email_verification, true)
          end

          should("succeed") do
            put_auth(admin_user_path(@user), @admin, params: { user: { level: User::Levels::TRUSTED } })

            assert_redirected_to(user_path(@user))
            @user.reload

            assert_equal(User::Levels::TRUSTED, @user.level)
          end

          should("prevent invalid emails") do
            put_auth(admin_user_path(@user), @admin, params: { user: { email: "invalid" } })
            @user.reload

            assert_equal("", @user.email)
          end
        end

        context("on a user with duplicate email") do
          setup do
            @user1 = create(:user, email: "test@gayfur.city")
            @user2 = create(:user, email: "test@gayfur.city")
            stub_admin_config(:enable_email_verification, true)
          end

          should("allow editing if the email is not changed") do
            put_auth(admin_user_path(@user1), @admin, params: { user: { level: User::Levels::TRUSTED } })
            @user1.reload

            assert_equal(User::Levels::TRUSTED, @user1.level)
          end

          should("allow changing the email") do
            put_auth(admin_user_path(@user1), @admin, params: { user: { email: "abc@gayfur.city" } })
            @user1.reload

            assert_equal("abc@gayfur.city", @user1.email)
          end
        end

        context("when updating the verification of emails") do
          should("allow setting to true") do
            user = create(:user, email_verified: false)
            put_auth(admin_user_path(user), @admin, params: { user: { email_verified: "true" } })

            assert_predicate(user.reload, :is_verified?)
          end

          should("allow setting to false") do
            user = create(:user)
            put_auth(admin_user_path(user), @admin, params: { user: { email_verified: "false" } })

            assert_not_predicate(user.reload, :is_verified?)
          end
        end

        context("modactions") do
          setup do
            @user = create(:user)
          end

          should("be created when level is changed") do
            assert_difference("ModAction.count", 1) do
              put_auth(admin_user_path(@user), @admin, params: { user: { level: User::Levels::TRUSTED } })
            end
            assert_equal("user_level_change", ModAction.last.action)
          end

          should("be created when flags are changed") do
            assert_difference("ModAction.count", 1) do
              put_auth(admin_user_path(@user), @admin, params: { user: { can_approve_posts: true } })
            end
            assert_equal("user_flags_change", ModAction.last.action)
          end

          should("not be created when an error occurs") do
            assert_no_difference("ModAction.count") do
              put_auth(admin_user_path(@user), @admin, params: { user: { manage_tag_change_requests: true, no_aibur_voting: true } })
            end
          end
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::ADMIN).put { admin_user_path(@user) }.params({ user: { level: User::Levels::TRUSTED } }).success(:redirect)
            access.gte(User::Levels::ADMIN).json.put { admin_user_path(@user) }.params({ user: { level: User::Levels::TRUSTED } })
          end
        end
      end

      context("password_reset action") do
        setup do
          @api_key = create(:api_key, user: @user)
        end

        should("remove api keys when invalidating the old password") do
          post_auth(password_reset_admin_user_path(@user), @admin, params: { admin: { password: "password", invalidate_old_password: "1" } })

          assert_response(:success)
          assert_raises(ActiveRecord::RecordNotFound) { @api_key.reload }
        end

        should("not work after too many failed attempts") do
          10.times { PasswordCheck.error_for(@admin, "wrong") }
          post_auth(password_reset_admin_user_path(@user), @admin, params: { admin: { password: "password" } })

          assert_redirected_to(request_password_reset_admin_user_path(@user))
          assert_equal(0, UserPasswordResetNonce.where(user_id: @user.id).count)
        end

        should("replace earlier reset links") do
          old = create(:user_password_reset_nonce, user: @user)
          post_auth(password_reset_admin_user_path(@user), @admin, params: { admin: { password: "password" } })

          assert_not(UserPasswordResetNonce.exists?(old.id))
          assert_equal(1, UserPasswordResetNonce.where(user_id: @user.id).count)
        end

        should("keep api keys otherwise") do
          post_auth(password_reset_admin_user_path(@user), @admin, params: { admin: { password: "password" } })

          assert_response(:success)
          assert_nothing_raised { @api_key.reload }
        end
      end

      context("update_blacklist action") do
        should("update the blacklist") do
          post_auth(update_blacklist_admin_user_path(@user), @admin, params: { user: { blacklisted_tags: "foo" } })

          assert_equal("foo", @user.reload.blacklisted_tags)
        end

        should("reject a missing user param") do
          post_auth(update_blacklist_admin_user_path(@user), @admin, params: { user: "foo" })

          assert_response(:bad_request)
        end
      end
    end
  end
end
