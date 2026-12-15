# frozen_string_literal: true

require("test_helper")

class UsersControllerTest < ActionDispatch::IntegrationTest
  def stub_siteverify(**result)
    stub_request(:post, Turnstile::VERIFY_URL)
      .to_return(body: { success: true, action: "signup", hostname: Turnstile.hostname }.merge(result).to_json)
  end

  context("The users controller") do
    setup do
      @user = create(:user)
    end

    context("home action") do
      should("use the user's name") do
        get_auth(home_users_path, @user)

        assert_response(:success)
        assert_select("meta[name='current-user-name'][content=?]", @user.name)
        assert_select("a[href=?]", comments_path(group_by: :comment, search: { body_matches: @user.name }))
      end
    end

    context("index action") do
      should("list all users") do
        get(users_path)

        assert_response(:success)
      end

      should("list users without an email to admins") do
        create(:user, email: nil)
        get_auth(users_path, create(:admin_user))

        assert_response(:success)
      end

      should("not redirect for /users?name=<name> if invalid") do
        get(users_path, params: { name: "some_name" })

        assert_response(:not_found)
      end

      should("redirect for /users?name=<name> if valid") do
        get(users_path, params: { name: @user.name })

        assert_redirected_to(user_path(@user))
      end

      should("list all users (with search)") do
        get(users_path, params: { search: { name_matches: @user.name } })

        assert_response(:success)
      end

      should("list all users (with blank search parameters)") do
        get(users_path, params: { search: { level: "", name: "test" } })

        assert_redirected_to(users_path(search: { name: "test" }))
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ANONYMOUS).get(users_path)
          access.gte(User::Levels::ANONYMOUS).json.get(users_path)
        end
      end

      context("search parameters") do
        subject { users_path }
        setup do
          ApplicationRecord.connection.execute("TRUNCATE users CASCADE")
          @user = create(:user, email: "foo@example.com", name: "bar", last_ip_addr: "127.0.0.2", profile_about: "baz")
          @admin = create(:admin_user, can_approve_posts: true, unrestricted_uploads: true, can_manage_aibur: true, can_upload_in_progress: true)
          @post = create(:post, uploader: @user)
          @user.update_columns(avatar_id: @post.id)
        end

        asserts do
          search(:level, User::Levels::MEMBER).records { [@user] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
          search(:avatar_id).value { @post.id }.records { [@user] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
          search(:email_matches, "foo@example.com").records { [@user] }.user { @admin }.ignore(%w[updated_at last_logged_in_at])
          search(:name_matches, "bar").records { [@user] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
          search(:ip_addr, "127.0.0.2").records { [@user] }.user { @admin }.ignore(%w[updated_at last_logged_in_at])
          search(:about_me, "baz").records { [@user] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
          search(:min_level, User::Levels::MEMBER).records { [@admin, @user] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
          search(:max_level, User::Levels::MEMBER).records { [@user] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
          search(:can_approve_posts, "true").records { [@admin] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
          search(:unrestricted_uploads, "true").records { [@admin] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
          search(:can_manage_aibur, "true").records { [@admin] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
          search(:can_upload_in_progress, "true").records { [@admin] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
          search.shared.records { [@admin, @user] }.user { @user }.ignore(%w[updated_at last_logged_in_at])
        end
      end
    end

    context("show action") do
      setup do
        # flesh out profile to get more test coverage of user presenter.
        create(:post, uploader: @user, tag_string: "fav:#{@user.name}")
      end

      should("render") do
        get(user_path(@user))

        assert_response(:success)
      end

      should("show hidden attributes to the owner") do
        get_auth(user_path(@user), @user, params: { format: :json })
        json = response.parsed_body

        assert_response(:success)
        assert_not_nil(json["last_logged_in_at"])
      end

      should("not show hidden attributes to others") do
        @another = create(:user)

        get_auth(user_path(@another), @user, params: { format: :json })
        json = response.parsed_body

        assert_response(:success)
        assert_nil(json["last_logged_in_at"])
      end

      should("only show the favorite count when favorites are visible") do
        @another = create(:user)
        get_auth(user_path(@another), @user, params: { format: :json })

        assert_equal(0, response.parsed_body["favorite_count"])

        @another.update_columns(bit_prefs: @another.bit_prefs | User::Preferences::ENABLE_PRIVACY_MODE)
        get_auth(user_path(@another), @user, params: { format: :json })

        assert_not(response.parsed_body.key?("favorite_count"))
        get_auth(user_path(@another), @another, params: { format: :json })

        assert_equal(0, response.parsed_body["favorite_count"])
        get_auth(user_path(@another), create(:moderator_user), params: { format: :json })

        assert_equal(0, response.parsed_body["favorite_count"])
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ANONYMOUS).get { user_path(@user) }
          access.gte(User::Levels::ANONYMOUS).json.get { user_path(@user) }
        end
      end
    end

    context("new action") do
      setup do
        Fennec.config.stubs(:turnstile_enabled).returns(false)
      end

      should("redirect to the sign in page") do
        get(new_user_path)

        assert_redirected_to(new_session_path)
      end

      should("redirect to the sign in page even when signups are disabled") do
        AdminConfig.instance.stubs(:enable_signups?).returns(false)
        get(new_user_path)

        assert_redirected_to(new_session_path)
      end

      should("preserve the name param in the redirect") do
        get(new_user_path, params: { name: "xxx" })

        assert_redirected_to(new_session_path(name: "xxx"))
      end
    end

    context("create action") do
      should("create a user") do
        assert_difference(-> { User.count }, 1) do
          post(users_path, params: { user: { name: "xxx", password: "xxxxx1", password_confirmation: "xxxxx1" } })
        end
        created_user = User.find(session[:user_id])

        assert_equal("xxx", created_user.name)
        assert_equal(AdminConfig.instance.records_per_page, created_user.per_page)
        assert_not_nil(created_user.last_ip_addr)
        assert_predicate(created_user.user_events.user_creation, :exists?)
      end

      context("with turnstile enabled") do
        setup do
          Fennec.config.stubs(:turnstile_enabled).returns(true)
          Fennec.config.stubs(:turnstile_site_key).returns("test-sitekey")
          Fennec.config.stubs(:turnstile_secret_key).returns("test-secret")
          @params = { "user": { name: "turnstile_user", password: "xxxxx1", password_confirmation: "xxxxx1" }, "cf-turnstile-response": "token" }
        end

        should("create the user when the token is valid") do
          request = stub_siteverify.with(body: hash_including("secret" => "test-secret", "response" => "token", "remoteip" => "127.0.0.1"))

          assert_difference(-> { User.count }, 1) { post(users_path, params: @params) }
          assert_requested(request)
        end

        should("not create the user when the token is rejected") do
          stub_siteverify(success: false)

          assert_no_difference(-> { User.count }) { post(users_path, params: @params) }
        end

        should("not accept a token for another form") do
          stub_siteverify(action: "login")

          assert_no_difference(-> { User.count }) { post(users_path, params: @params) }
        end

        should("not accept a token for another site") do
          stub_siteverify(hostname: "other.example")

          assert_no_difference(-> { User.count }) { post(users_path, params: @params) }
        end

        should("not create the user without a token") do
          assert_no_difference(-> { User.count }) { post(users_path, params: @params.except(:"cf-turnstile-response")) }
          assert_not_requested(:post, Turnstile::VERIFY_URL)
        end

        should("not create the user when cloudflare fails") do
          stub_request(:post, Turnstile::VERIFY_URL).to_return(status: 500)

          assert_no_difference(-> { User.count }) { post(users_path, params: @params) }

          stub_request(:post, Turnstile::VERIFY_URL).to_timeout

          assert_no_difference(-> { User.count }) { post(users_path, params: @params) }
        end

        should("show the widget on the signup forms") do
          get(new_session_path)

          assert_select(".cf-turnstile[data-sitekey='test-sitekey'][data-action='signup']")
        end
      end

      context("with sockpuppet validation enabled") do
        setup do
          AdminConfig.any_instance.stubs(:enable_sock_puppet_validation).returns(true)
          @user.update_columns(last_ip_addr: "127.0.0.1")
        end

        should("not allow registering multiple accounts with the same IP") do
          assert_difference("User.count", 0) do
            post(users_path, params: { user: { name: "dupe", password: "xxxxx1", password_confirmation: "xxxxx1" } })
          end
        end
      end

      context("with a duplicate username") do
        setup do
          create(:user, name: "test123")
        end

        should("prevent creation") do
          assert_no_difference(-> { User.count }) do
            post(users_path, params: { user: { name: "TEst123", password: "xxxxx1", password_confirmation: "xxxxx1" } })

            assert_match(/Name already exists/, flash[:notice])
          end
        end
      end

      context("with email validation") do
        setup do
          AdminConfig.any_instance.stubs(:enable_email_verification).returns(true)
        end

        should("reject invalid emails") do
          assert_no_difference(-> { User.count }) do
            post(users_path, params: { user: { name: "test", password: "xxxxxx", password_confirmation: "xxxxxx" } })

            assert_match(/Email can't be blank/, flash[:notice])
            post(users_path, params: { user: { name: "test", password: "xxxxxx", password_confirmation: "xxxxxx", email: "invalid" } })

            assert_match(/Email is invalid/, flash[:notice])
          end
        end

        should("reject duplicate emails") do
          create(:user, email: "valid@gayfur.city")

          assert_no_difference(-> { User.count }) do
            post(users_path, params: { user: { name: "test2", password: "xxxxxx", password_confirmation: "xxxxxx", email: "VaLid@gayfur.city" } })

            assert_match(/Email has already been taken/, flash[:notice])
          end
        end
      end
    end

    context("edit action") do
      setup do
        @user = create(:user)
      end

      should("render") do
        get_auth(edit_users_path, @user)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).get(edit_users_path)
        end
      end
    end

    context("update action") do
      setup do
        @user = create(:user)
      end

      should("update a user") do
        post_auth(update_users_path, @user, params: { user: { favorite_tags: "xyz" } })
        @user.reload

        assert_equal("xyz", @user.favorite_tags)
      end

      context("changing the level") do
        setup do
          @cuser = create(:user)
        end

        should("not work") do
          post_auth(update_users_path, @cuser, params: { user: { level: User::Levels::MODERATOR } })
          @user.reload

          assert_equal(User::Levels::MEMBER, @user.level)
        end
      end

      context("for a user with blank email") do
        setup do
          @user = create(:user, email: "")
          AdminConfig.any_instance.stubs(:enable_email_verification).returns(true)
        end

        should("force them to update their email") do
          post_auth(update_users_path, @user, params: { user: { comment_threshold: "-100" } })

          assert_match(/Email can't be blank/, flash[:notice])
        end
      end

      should("change password") do
        post_auth(update_users_path, @user, params: { user: { old_password: "password", password: "password2", password_confirmation: "password2" } })
        @user.reload

        assert(@user.bcrypt_password.is_password?("password2"))
        assert_predicate(@user.user_events.password_change, :exists?)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).post(update_users_path).params({ user: { favorite_tags: "xyz" } }).success(:redirect)
          access.gte(User::Levels::REJECTED).json.post(update_users_path).params({ user: { favorite_tags: "xyz" } })
        end
      end
    end

    context("custom css") do
      should("return the correct styling") do
        @user.update_columns(custom_style: "body { display:none; }")
        get_auth(custom_style_users_path(format: :css), @user)

        assert_response(:success)
        assert_equal("body { display:none !important; }", @response.body.strip)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).get(custom_style_users_path).format(:css).anonymous(:forbidden)
        end
      end
    end

    context("unban action") do
      should("work") do
        mod = create(:moderator_user)
        @user.ban!(mod)

        assert_predicate(@user.reload, :is_banned?)
        assert_difference({ "Ban.count" => 0, "ModAction.count" => 1 }) do
          put_auth(unban_user_path(@user), mod)

          assert_redirected_to(user_path(@user))
        end
        assert_not(@user.reload.is_banned?)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::MODERATOR).put { unban_user_path(create(:banned_user)) }.success(:redirect)
          access.gte(User::Levels::MODERATOR).json.put { unban_user_path(create(:banned_user)) }
        end
      end
    end
  end
end
