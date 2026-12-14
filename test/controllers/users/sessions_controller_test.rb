# frozen_string_literal: true

require("test_helper")

module Users
  class SessionsControllerTest < ActionDispatch::IntegrationTest
    context("the user sessions controller") do
      setup do
        @user = create(:user)
        @other_session = create(:user_session, user: @user, user_agent: "Mozilla/5.0 (Windows NT 10.0) Firefox/140.0")
      end

      context("index action") do
        should("list the user's own active sessions") do
          revoked = create(:user_session, user: @user, revoked_at: Time.now)
          someone_else = create(:user_session)
          get_auth(user_sessions_path, @user, params: { format: :json })

          assert_response(:success)
          ids = response.parsed_body.pluck("id")

          assert_includes(ids, @other_session.id)
          assert_not_includes(ids, revoked.id)
          assert_not_includes(ids, someone_else.id)
          assert_not(response.parsed_body.first.key?("secret_digest"))
        end

        should("be linked from the settings with a search the user can use") do
          [@user, create(:admin_user)].each do |user|
            get_auth(edit_users_path, user)
            link = css_select("#security-settings-section a[href^='#{user_sessions_path}']").first["href"]
            get(link)

            assert_response(:success, link)
          end
        end

        should("render") do
          get_auth(user_sessions_path, @user)

          assert_response(:success)
          assert_select("td", text: /Firefox on Windows/)
        end

        should("let admins see everyone's sessions") do
          get_auth(user_sessions_path, create(:admin_user), params: { format: :json })

          assert_includes(response.parsed_body.pluck("id"), @other_session.id)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::REJECTED).get(user_sessions_path)
            access.none.api_key.get(user_sessions_path)
          end
        end

        context("search parameters") do
          subject { user_sessions_path }
          setup do
            UserSession.delete_all
            @admin = create(:admin_user)
            @user_session = create(:user_session, user: @user, user_agent: "foo", created_ip: "10.0.0.1", last_ip: "10.0.0.2")
            @revoked = create(:user_session, user: @user, revoked_at: Time.now, revoked_reason: "user")
          end

          asserts do
            search(:is_active, "false").records { [@revoked] }.user { @user }
            search(:user_agent, "foo").records { [@user_session] }.user { @admin }
            search(:ip_addr, "10.0.0.1").records { [@user_session] }.user { @admin }
            search(:ip_addr, "10.0.0.2").records { [@user_session] }.user { @admin }
            search(:revoked_reason, "user").records { [@revoked] }.user { @admin }
            search(:user_id).value { @user.id }.records { [@revoked, @user_session] }.user { @admin }
            search(:user_name).value { @user.name }.records { [@revoked, @user_session] }.user { @admin }
            search.shared(%i[id]).records { [@user_session] }.user { @user }
          end
        end
      end

      context("destroy action") do
        should("revoke the session") do
          delete_auth(user_session_path(@other_session), @user)

          assert_redirected_to(user_sessions_path)
          assert_equal("user", @other_session.reload.revoked_reason)
        end

        should("not revoke the current session") do
          login_as(@user)
          delete(user_session_path(@user.user_sessions.order(:id).last))

          assert_response(:unprocessable_content)
        end

        should("not revoke someone else's session") do
          delete_auth(user_session_path(@other_session), create(:user))

          assert_response(:forbidden)
          assert_predicate(@other_session.reload, :active?)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::REJECTED).delete { |user| user_session_path(create(:user_session, user: user)) }.success(:redirect)
            access.gte(User::Levels::REJECTED).json.delete { |user| user_session_path(create(:user_session, user: user)) }
            access.none.api_key.delete { |user| user_session_path(create(:user_session, user: user)) }
          end
        end
      end

      context("revoke_others action") do
        should("revoke every session but the current one") do
          put_auth(revoke_others_user_sessions_path, @user)

          assert_redirected_to(user_sessions_path)
          assert_not_predicate(@other_session.reload, :active?)
          assert_equal(1, @user.user_sessions.active.count)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::REJECTED).put(revoke_others_user_sessions_path).success(:redirect)
            access.gte(User::Levels::REJECTED).json.put(revoke_others_user_sessions_path)
            access.none.api_key.put(revoke_others_user_sessions_path)
          end
        end
      end
    end
  end
end
