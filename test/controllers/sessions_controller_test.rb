# frozen_string_literal: true

require("test_helper")

class SessionsControllerTest < ActionDispatch::IntegrationTest
  context("the sessions controller") do
    context("new action") do
      should("render") do
        get(new_session_path)

        assert_response(:success)
      end
    end

    context("create action") do
      should("store a user agent with invalid utf-8") do
        user = create(:user, password: "password")
        post(session_path, params: { session: { name: user.name, password: "password" } }, headers: { "User-Agent" => "Mozilla/5.0 \xFF\xFEbad".b })

        assert_equal(user.id, session[:user_id])
        assert_equal("Mozilla/5.0 bad", UserSession.where(user: user).last.user_agent)
        assert_equal("Mozilla/5.0 bad", user.user_events.last.user_agent)
      end

      should("lock out an ip after too many failed logins") do
        user = create(:user, password: "password")
        15.times { post(session_path, params: { session: { name: user.name, password: "wrong" } }) }
        post(session_path, params: { session: { name: user.name, password: "password" } })

        assert_nil(session[:user_id])
      end

      context("with too many failed logins for one account") do
        setup do
          @user = create(:user, password: "password")
          # spread across ips so the per-ip limit isn't what stops them
          20.times { |i| post(session_path, params: { session: { name: @user.name, password: "wrong" } }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" }) }
        end

        should("refuse logins from new ips") do
          post(session_path, params: { session: { name: @user.name, password: "password" } }, env: { "REMOTE_ADDR" => "198.51.100.1" })

          assert_nil(session[:user_id])
          assert_redirected_to(new_session_path)
        end

        should("allow logins from an ip the user has logged in from") do
          @user.update_columns(last_ip_addr: "198.51.100.1")
          post(session_path, params: { session: { name: @user.name, password: "password" } }, env: { "REMOTE_ADDR" => "198.51.100.1" })

          assert_equal(@user.id, session[:user_id])
        end

        should("count names that don't exist") do
          20.times { |i| post(session_path, params: { session: { name: "nobody_here", password: "wrong" } }, env: { "REMOTE_ADDR" => "192.0.2.#{i}" }) }
          RateLimiter.any_instance.expects(:hit!).never
          post(session_path, params: { session: { name: "nobody_here", password: "wrong" } }, env: { "REMOTE_ADDR" => "198.51.100.1" })
        end

        context("with turnstile enabled") do
          setup do
            Turnstile.stubs(:enabled?).returns(true)
          end

          should("ask for a captcha") do
            post(session_path, params: { session: { name: @user.name, password: "password" } }, env: { "REMOTE_ADDR" => "198.51.100.1" })

            assert_nil(session[:user_id])
            assert_redirected_to(new_session_path(captcha: 1))
          end

          should("show the captcha on the login page") do
            get(new_session_path(captcha: 1))

            assert_select(".cf-turnstile[data-action=login]")
          end

          should("allow logins with a solved captcha") do
            stub_request(:post, Turnstile::VERIFY_URL).to_return(body: { success: true, action: "login", hostname: Turnstile.hostname }.to_json)
            post(session_path, params: { "session": { name: @user.name, password: "password" }, "cf-turnstile-response": "token" }, env: { "REMOTE_ADDR" => "198.51.100.1" })

            assert_equal(@user.id, session[:user_id])
          end
        end
      end

      should("create a new session") do
        @user = create(:user)

        post(session_path, params: { session: { name: @user.name, password: "password" } })
        @user.reload

        assert_redirected_to(posts_path)
        assert_not_nil(@user.last_ip_addr)
        assert_equal(@user.id, session[:user_id])
        assert_predicate(@user.user_events.login, :exists?)
        assert_equal(1, @user.user_sessions.active.count)
        assert_equal(@user.user_sessions.first, @user.user_events.login.first.user_session)
      end

      should("keep the same session when reauthenticating") do
        @user = create(:user)
        login_as(@user)
        post(session_path, params: { session: { name: @user.name, password: "password", type: "reauthenticate" } })

        assert_equal(1, @user.user_sessions.count)
      end

      should("end the previous login when logging in as someone else") do
        @user = create(:user)
        @other = create(:user)
        login_as(@user)
        login_as(@other)

        assert_equal(@other.id, session[:user_id])
        assert_not_predicate(@user.user_sessions.first, :active?)
      end

      should("not log the user in yet if they have 2FA enabled") do
        @user = create(:user_with_mfa)

        post(session_path, params: { session: { name: @user.name, password: "password" } })

        assert_response(:success)
        assert_nil(session[:user_id])
        assert_predicate(@user.user_events.mfa_login_pending_verification, :exists?)
      end

      should("not log the user in yet if they only have a passkey registered") do
        @user = create(:user)
        register_fake_passkey_for(@user)

        post(session_path, params: { session: { name: @user.name, password: "password" } })

        assert_response(:success)
        assert_select("#passkey-login-button")
        assert_select("#new_mfa", false)
        assert_nil(session[:user_id])
        assert_predicate(@user.user_events.mfa_login_pending_verification, :exists?)
      end

      should("not reauthenticate the user yet if they have 2FA enabled") do
        @user = create(:user_with_mfa)

        post(session_path, params: { session: { name: @user.name, password: "password", type: "reauthenticate" } })

        assert_response(:success)
        assert_nil(session[:user_id])
        assert_predicate(@user.user_events.mfa_reauthenticate_pending_verification, :exists?)
      end

      should("not update last_ip_addr for banned accounts") do
        @user = create(:banned_user)

        get_auth(posts_path, @user, params: { format: :json })
        @user.reload

        assert_nil(@user.last_ip_addr)
        assert_predicate(@user.user_events.banned_login, :exists?)
      end

      should("fail when provided an invalid password") do
        @user = create(:user, password: "xxxxxx", password_confirmation: "xxxxxx")
        post(session_path, params: { session: { name: @user.name, password: "yyy" } })

        assert_nil(session[:user_id])
        assert_equal("Username/Password was incorrect", flash[:notice])
        assert_predicate(@user.user_events.failed_login, :exists?)
      end

      should("only say an invalidated password has to be reset when it's correct") do
        @user = create(:user)
        @user.invalidate_password!
        post(session_path, params: { session: { name: @user.name, password: "wrong" } })

        assert_equal("Username/Password was incorrect", flash[:notice])

        post(session_path, params: { session: { name: @user.name, password: "password" } })

        assert_response(:bad_request)
        assert_match(/You must reset your password/, response.body)
        assert_nil(session[:user_id])
      end
    end

    context("a login") do
      setup do
        @user = create(:user)
      end

      should("end when its session is revoked") do
        login_as(@user)
        @user.user_sessions.first.revoke!("user")
        get(home_users_path)

        assert_nil(session[:user_id])
      end

      should("end when its session expires") do
        login_as(@user)
        @user.user_sessions.first.update_columns(expires_at: 1.minute.ago)
        get(home_users_path)

        assert_nil(session[:user_id])
      end

      should("not work from a session without a login row") do
        login_as(@user)
        session_cookie = cookies["_fennec_session"]
        @user.user_sessions.delete_all
        cookies["_fennec_session"] = session_cookie
        get(users_path(format: :json, search: { id: @user.id }))

        assert_nil(session[:user_id])
      end

      should("come back from the remember cookie") do
        post(session_path, params: { session: { name: @user.name, password: "password", remember: "1" } })
        remember = cookies["remember"]
        reset!
        cookies["remember"] = remember
        get(posts_path)

        assert_equal(@user.id, session[:user_id])
        assert_predicate(@user.user_sessions.first, :remember)
      end

      should("not come back from the remember cookie after being revoked") do
        post(session_path, params: { session: { name: @user.name, password: "password", remember: "1" } })
        remember = cookies["remember"]
        @user.user_sessions.first.revoke!("user")
        reset!
        cookies["remember"] = remember
        get(posts_path)

        assert_nil(session[:user_id])
      end

      should("not be remembered when remember is unchecked") do
        post(session_path, params: { session: { name: @user.name, password: "password", remember: "0" } })

        assert_not_predicate(@user.user_sessions.first, :remember)
        assert_predicate(cookies["remember"], :blank?)
      end

      should("survive changing its own password, but end the others") do
        other = create(:user_session, user: @user)
        login_as(@user)
        post(update_users_path, params: { user: { old_password: "password", password: "new_password", password_confirmation: "new_password" } })
        get(home_users_path)

        assert_equal(@user.id, session[:user_id])
        assert_equal("password_change", other.reload.revoked_reason)
      end

      should("end when the password is reset") do
        login_as(@user)
        @user.upgrade_password("new_password")
        get(home_users_path)

        assert_nil(session[:user_id])
        assert_equal("password_change", @user.user_sessions.first.revoked_reason)
      end
    end

    context("destroy action") do
      should("clear the session") do
        @user = create(:user)

        post(session_path, params: { session: { name: @user.name, password: "password" } })

        assert_not_nil(session[:user_id])
        assert_not_nil(session[:last_authenticated_at])

        delete_auth(session_path, @user)

        assert_redirected_to(posts_path)
        assert_nil(session[:user_id])
        assert_nil(session[:last_authenticated_at])
        assert_predicate(@user.user_events.logout, :exists?)
        assert_equal("logout", @user.user_sessions.first.revoked_reason)
      end
    end

    context("verify_mfa action") do
      should("redirect to a local url") do
        @user = create(:user_with_mfa)

        post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: @user.mfa.code, url: "/wiki_pages" } })

        assert_redirected_to("/wiki_pages")
      end

      should("not redirect to another site") do
        ["//evil.example", "/\\evil.example", "/\t/evil.example", "https://evil.example/"].each do |url|
          @user = create(:user_with_mfa)

          post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: @user.mfa.code, url: url } })

          assert_redirected_to(posts_path, "for #{url.inspect}")
        end
      end

      should("log the user in if they enter the correct 2FA code") do
        @user = create(:user_with_mfa)

        post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: @user.mfa.code } })

        assert_redirected_to(posts_path)
        assert_equal(@user.id, session[:user_id])
        assert_not_nil(@user.reload.last_ip_addr)
        assert_predicate(@user.user_events.mfa_login, :exists?)
      end

      should("log the user in if they enter a 2FA code that was generated less than 30 seconds ago") do
        @user = create(:user_with_mfa)
        code = travel_to(25.seconds.ago) { @user.mfa.code }

        post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: code } })

        assert_redirected_to(posts_path)
        assert_equal(@user.id, session[:user_id])
        assert_not_nil(@user.reload.last_ip_addr)
        assert_predicate(@user.user_events.mfa_login, :exists?)
      end

      should("log the user in if they enter a 2FA code that was generated less than 30 in the future") do
        @user = create(:user_with_mfa)
        code = travel_to(25.seconds.from_now) { @user.mfa.code }

        post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: code } })

        assert_redirected_to(posts_path)
        assert_equal(@user.id, session[:user_id])
        assert_not_nil(@user.reload.last_ip_addr)
        assert_predicate(@user.user_events.mfa_login, :exists?)
      end

      should("not log the user in if they enter a 2FA code that was generated more than a minute ago") do
        @user = create(:user_with_mfa)
        code = travel_to(65.seconds.ago) { @user.mfa.code }

        post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: code } })

        assert_response(:success)
        assert_nil(session[:user_id])
        assert_predicate(@user.user_events.mfa_failed_login, :exists?)
      end

      should("not log the user in if they enter a 2FA code that was generated more than a minute in the future") do
        @user = create(:user_with_mfa)
        code = travel_to(65.seconds.from_now) { @user.mfa.code }

        post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: code } })

        assert_response(:success)
        assert_nil(session[:user_id])
        assert_predicate(@user.user_events.mfa_failed_login, :exists?)
      end

      should("not log the user in if they enter a previously used 2FA code") do
        @user = create(:user_with_mfa)
        code = @user.mfa.code
        @user.update_column(:mfa_last_used_at, Time.now)

        post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: code } })

        assert_response(:success)
        assert_nil(session[:user_id])
        assert_predicate(@user.user_events.mfa_failed_login, :exists?)
      end

      should("not log the user in if they enter an invalid 2FA code") do
        @user = create(:user_with_mfa)
        code = "123456"

        post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: code } })

        assert_response(:success)
        assert_nil(session[:user_id])
        assert_predicate(@user.user_events.mfa_failed_login, :exists?)
      end

      context("when given a backup code") do
        should("log the user in if they enter a correct backup code") do
          @user = create(:user_with_mfa)
          backup_code = @user.backup_codes.first

          post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: backup_code } })

          assert_redirected_to(posts_path)
          assert_equal(@user.id, session[:user_id])
          assert_not_nil(@user.reload.last_ip_addr)
          assert_not(@user.backup_codes.include?(backup_code))
          assert_predicate(@user.user_events.backup_code_login, :exists?)
        end

        should("not log the user in if they enter an incorrect backup code") do
          @user = create(:user_with_mfa)
          backup_code = "abcd-1234"

          post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: backup_code } })

          assert_response(:success)
          assert_nil(session[:user_id])
          assert_nil(@user.reload.last_ip_addr)
          assert_predicate(@user.user_events.mfa_failed_login, :exists?)
        end
      end

      context("reauthenticate") do
        should("reauthenticate the user if they enter the correct 2FA code") do
          @user = create(:user_with_mfa)

          post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: @user.mfa.code, type: "reauthenticate" } })

          assert_redirected_to(posts_path)
          assert_equal(@user.id, session[:user_id])
          assert_not_nil(@user.reload.last_ip_addr)
          assert_predicate(@user.user_events.mfa_reauthenticate, :exists?)
        end

        should("not reauthenticate the user if they enter an invalid 2FA code") do
          @user = create(:user_with_mfa)
          code = "123456"

          post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: code, type: "reauthenticate" } })

          assert_response(:success)
          assert_nil(session[:user_id])
          assert_predicate(@user.user_events.mfa_failed_reauthenticate, :exists?)
        end

        context("when given a backup code") do
          should("reauthenticate the user if they enter a correct backup code") do
            @user = create(:user_with_mfa)
            backup_code = @user.backup_codes.first

            post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: backup_code, type: "reauthenticate" } })

            assert_redirected_to(posts_path)
            assert_equal(@user.id, session[:user_id])
            assert_not_nil(@user.reload.last_ip_addr)
            assert_not(@user.backup_codes.include?(backup_code))
            assert_predicate(@user.user_events.backup_code_reauthenticate, :exists?)
          end

          should("not reauthenticate the user if they enter an incorrect backup code") do
            @user = create(:user_with_mfa)
            backup_code = "abcd-1234"

            post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: backup_code, type: "reauthenticate" } })

            assert_response(:success)
            assert_nil(session[:user_id])
            assert_nil(@user.reload.last_ip_addr)
            assert_predicate(@user.user_events.mfa_failed_reauthenticate, :exists?)
          end
        end
      end
    end

    context("with too many failed 2FA attempts") do
      setup do
        @user = create(:user_with_mfa)
        10.times { post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: "000000" } }) }
      end

      should("refuse a correct code") do
        post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: @user.mfa.code } })

        assert_response(:success)
        assert_nil(session[:user_id])
        assert_includes(response.body, "Too many failed attempts")
      end

      should("refuse passkeys") do
        SessionCreator.any_instance.expects(:verify_passkey).never
        post(verify_passkey_session_path, params: { passkey: { user_id: @user.signed_id(purpose: :verify_mfa), credential: "{}", signed_challenge: "x" } })

        assert_response(:success)
        assert_nil(session[:user_id])
      end

      should("allow a correct code from an ip the user has logged in from") do
        @user.update_columns(last_ip_addr: "127.0.0.1")
        post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: @user.mfa.code } })

        assert_equal(@user.id, session[:user_id])
      end

      should("allow a correct code after the window") do
        travel(61.minutes) do
          post(verify_mfa_session_path, params: { mfa: { user_id: @user.signed_id(purpose: :verify_mfa), code: @user.mfa.code } })
        end

        assert_equal(@user.id, session[:user_id])
      end
    end

    context("verify_passkey action") do
      should("log the user in if they authenticate with a registered passkey") do
        @user = create(:user)
        passkey = register_fake_passkey_for(@user)
        options, signed_challenge = Passkey.options_for_authentication(@user)
        credential = fake_webauthn_client.get(challenge: options.challenge, allow_credentials: [passkey.external_id])

        post(verify_passkey_session_path, params: { passkey: { user_id: @user.signed_id(purpose: :verify_mfa), credential: credential.to_json, signed_challenge: signed_challenge } })

        assert_redirected_to(posts_path)
        assert_equal(@user.id, session[:user_id])
        assert_not_nil(@user.reload.last_ip_addr)
        assert_predicate(@user.user_events.passkey_login, :exists?)
      end

      should("not log the user in with a tampered signed challenge") do
        @user = create(:user)
        passkey = register_fake_passkey_for(@user)
        options, = Passkey.options_for_authentication(@user)
        credential = fake_webauthn_client.get(challenge: options.challenge, allow_credentials: [passkey.external_id])

        post(verify_passkey_session_path, params: { passkey: { user_id: @user.signed_id(purpose: :verify_mfa), credential: credential.to_json, signed_challenge: "not-a-real-token" } })

        assert_response(:success)
        assert_nil(session[:user_id])
        assert_predicate(@user.user_events.passkey_failed_login, :exists?)
      end

      should("reauthenticate the user with a registered passkey") do
        @user = create(:user)
        passkey = register_fake_passkey_for(@user)
        options, signed_challenge = Passkey.options_for_authentication(@user)
        credential = fake_webauthn_client.get(challenge: options.challenge, allow_credentials: [passkey.external_id])

        post(verify_passkey_session_path, params: { passkey: { user_id: @user.signed_id(purpose: :verify_mfa), credential: credential.to_json, signed_challenge: signed_challenge, type: "reauthenticate" } })

        assert_redirected_to(posts_path)
        assert_predicate(@user.user_events.passkey_reauthenticate, :exists?)
      end
    end
  end
end
