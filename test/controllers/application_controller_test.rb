# frozen_string_literal: true

require("test_helper")

class ApplicationControllerTest < ActionDispatch::IntegrationTest
  context("The application controller") do
    should("return 406 Not Acceptable for a bad file extension") do
      get(posts_path, params: { format: :jpg })

      assert_response(:not_acceptable)

      get(posts_path, params: { format: :blah })

      assert_response(:not_acceptable)

      get(post_path("bad.json"))

      assert_response(:not_found)

      get(post_path("bad.jpg"))

      assert_response(:not_acceptable)

      get(post_path("bad.blah"))

      assert_response(:not_acceptable)
    end

    context("on a PaginationError") do
      should("return 410 Gone even with a bad file extension") do
        get(posts_path, params: { page: 999_999_999 }, as: :json)

        assert_response(:gone)

        get(posts_path, params: { page: 999_999_999 }, as: :jpg)

        assert_response(:gone)

        get(posts_path, params: { page: 999_999_999 }, as: :blah)

        assert_response(:gone)
      end
    end

    should("not let query params change the host of the latest link") do
      user = create(:moderator_user)
      post = create(:post)
      create(:post_flag, post: post, creator: user)
      get_auth(post_events_path, user, params: { host: "evil.example", protocol: "javascript", port: 1234, search: { post_id: post.id } })

      assert_response(:ok)
      assert_select("#subnav-latest-link") do |links|
        href = links.first["href"]

        assert(href.start_with?("/posts/events?"), "expected a relative link, got #{href}")
        query = Rack::Utils.parse_nested_query(URI.parse(href).query)

        assert_equal("evil.example", query["host"])
        assert_equal("javascript", query["protocol"])
        assert_equal(post.id.to_s, query.dig("search", "post_id"))
        assert_match(/\Ab\d+\z/, query["page"])
      end
    end

    context("on api authentication") do
      setup do
        @user = create(:user, password: "password")
        @api_key = create(:api_key, user: @user)

        ActionController::Base.allow_forgery_protection = true
      end

      teardown do
        ActionController::Base.allow_forgery_protection = false
      end

      context("using http basic auth") do
        should("succeed for api key matches") do
          basic_auth_string = "Basic #{::Base64.encode64("#{@user.name}:#{@api_key.key}")}"
          get(private_messages_path(format: :json), headers: { HTTP_AUTHORIZATION: basic_auth_string })

          assert_response(:success)
        end

        should("fail for api key mismatches") do
          basic_auth_string = "Basic #{::Base64.encode64("#{@user.name}:badpassword")}"
          get(edit_users_path, headers: { HTTP_AUTHORIZATION: basic_auth_string })

          assert_response(:unauthorized)
        end

        should("succeed for non-GET requests without a CSRF token") do
          assert_changes(-> { @user.reload.enable_safe_mode }, from: false, to: true) do
            basic_auth_string = "Basic #{::Base64.encode64("#{@user.name}:#{@api_key.key}")}"
            post(update_users_path, headers: { HTTP_AUTHORIZATION: basic_auth_string }, params: { user: { enable_safe_mode: "true" } }, as: :json)

            assert_response(:success)
          end
        end

        should("succeed for cross-origin non-GET requests without a CSRF token") do
          assert_changes(-> { @user.reload.enable_safe_mode }, from: false, to: true) do
            basic_auth_string = "Basic #{::Base64.encode64("#{@user.name}:#{@api_key.key}")}"
            post(update_users_path, headers: { HTTP_AUTHORIZATION: basic_auth_string, HTTP_ORIGIN: "https://other.example" }, params: { user: { enable_safe_mode: "true" } }, as: :json)

            assert_response(:success)
          end
        end
      end

      context("from a browser") do
        should("reject keys on html pages") do
          get(private_messages_path, params: { login: @user.name, api_key: @api_key.key })

          assert_response(:unauthorized)
          assert_equal(0, @api_key.reload.uses)

          get(private_messages_path, headers: { HTTP_AUTHORIZATION: "Basic #{::Base64.strict_encode64("#{@user.name}:#{@api_key.key}")}" })

          assert_response(:unauthorized)
          assert_equal(0, @api_key.reload.uses)
        end

        should("reject keys on navigations and embeds of api urls") do
          [{ "Sec-Fetch-Mode" => "navigate", "Sec-Fetch-Dest" => "document" }, { "Sec-Fetch-Mode" => "no-cors", "Sec-Fetch-Dest" => "image" }].each do |fetch_headers|
            get(private_messages_path(format: :json), params: { login: @user.name, api_key: @api_key.key }, headers: fetch_headers)

            assert_response(:unauthorized)
          end
          assert_equal(0, @api_key.reload.uses)
        end

        should("accept keys from fetch") do
          get(private_messages_path(format: :json), params: { login: @user.name, api_key: @api_key.key }, headers: { "Sec-Fetch-Mode" => "cors", "Sec-Fetch-Dest" => "empty", "Sec-Fetch-Site" => "same-origin" })

          assert_response(:success)
          assert_equal(1, @api_key.reload.uses)
        end

        should("not record the ip of a cross-site fetch as the key owner's") do
          @user.update_column(:last_ip_addr, "127.0.0.2")
          get(private_messages_path(format: :json), params: { login: @user.name, api_key: @api_key.key }, headers: { "Sec-Fetch-Mode" => "cors", "Sec-Fetch-Dest" => "empty", "Sec-Fetch-Site" => "cross-site" })

          assert_response(:success)
          assert_equal("127.0.0.2", @user.reload.last_ip_addr.to_s)

          get(private_messages_path(format: :json), params: { login: @user.name, api_key: @api_key.key })

          assert_equal("127.0.0.1", @user.reload.last_ip_addr.to_s)
        end
      end

      context("with a restricted key") do
        should("record the use when it's permitted") do
          @api_key.update!(permissions: %w[private_messages:index], permitted_ip_addresses: %w[127.0.0.1])
          get(private_messages_path(format: :json), params: { login: @user.name, api_key: @api_key.key })

          assert_response(:success)
          @api_key.reload

          assert_equal(1, @api_key.uses)
          assert_equal("127.0.0.1", @api_key.last_ip_address.to_s)
          assert_not_nil(@api_key.last_used_at)
        end

        should("log rejected requests without counting them as a use") do
          [{ permissions: %w[posts:index] }, { permitted_ip_addresses: %w[10.0.0.1] }].each do |restriction|
            api_key = create(:api_key, user: @user, **restriction)
            Reports.expects(:log_api_key_usage).with(api_key.id, "private_messages", "index", "GET", anything, "127.0.0.1").once
            get(private_messages_path(format: :json), params: { login: @user.name, api_key: api_key.key })

            assert_response(:forbidden)
            api_key.reload

            assert_equal(0, api_key.uses)
            assert_nil(api_key.last_used_at)
            assert_nil(api_key.last_ip_address)
          end
        end
      end

      context("with api keys disabled") do
        setup do
          stub_admin_config(:enable_api_keys, false)
        end

        should("reject api key authentication") do
          get(edit_users_path, params: { login: @user.name, api_key: @api_key.key })

          assert_response(:unauthorized)

          basic_auth_string = "Basic #{::Base64.encode64("#{@user.name}:#{@api_key.key}")}"
          get(edit_users_path, headers: { HTTP_AUTHORIZATION: basic_auth_string }, as: :json)

          assert_response(:unauthorized)
          assert_equal(0, @api_key.reload.uses)
        end
      end

      context("using the api_key parameter") do
        should("succeed for api key matches") do
          get(private_messages_path(format: :json), params: { login: @user.name, api_key: @api_key.key })

          assert_response(:success)
        end

        should("treat partial credentials as anonymous") do
          get(edit_users_path, params: { login: @user.name })

          assert_redirected_to(new_session_path(url: edit_users_path(login: @user.name)))

          get(edit_users_path, params: { api_key: @api_key.key })

          assert_redirected_to(new_session_path(url: edit_users_path(api_key: @api_key.key)))
          assert_equal(0, @api_key.reload.uses)
        end

        should("fail for api key mismatches") do
          get(edit_users_path, params: { login: @user.name, api_key: "bad" })

          assert_response(:unauthorized)
        end

        should("succeed for non-GET requests without a CSRF token") do
          assert_changes(-> { @user.reload.enable_safe_mode }, from: false, to: true) do
            post(update_users_path, params: { login: @user.name, api_key: @api_key.key, user: { enable_safe_mode: "true" } }, as: :json)

            assert_response(:success)
          end
        end

        should("succeed for same-origin non-GET requests without a CSRF token") do
          assert_changes(-> { @user.reload.enable_safe_mode }, from: false, to: true) do
            post(update_users_path, headers: { HTTP_ORIGIN: "http://www.example.com" }, params: { login: @user.name, api_key: @api_key.key, user: { enable_safe_mode: "true" } }, as: :json)

            assert_response(:success)
          end
        end

        should("require a CSRF token for cross-origin non-GET requests") do
          ["https://evil.example", "null"].each do |origin|
            post(update_users_path, headers: { HTTP_ORIGIN: origin }, params: { login: @user.name, api_key: @api_key.key, user: { enable_safe_mode: "true" } }, as: :json)

            assert_response(:forbidden)
            assert_not(@user.reload.enable_safe_mode)
          end
        end
      end

      context("without any authentication") do
        should("redirect to the login page") do
          get(edit_users_path)

          assert_redirected_to(new_session_path(url: edit_users_path))
        end

        should("not carry a key param into the login redirect") do
          get(edit_users_path, params: { key: "secret", page: 2 })

          assert_redirected_to(new_session_path(url: edit_users_path(page: 2)))
        end
      end

      context("with cookie-based authentication") do
        should("not allow non-GET requests without a CSRF token") do
          # get the csrf token from the login page so we can login
          get(new_session_path)

          assert_response(:success)
          token = css_select("form input[name=authenticity_token]").first["value"]

          # login
          post(session_path, params: { authenticity_token: token, session: { name: @user.name, password: "password" } })

          assert_redirected_to(posts_path)

          # try to submit a form with cookies but without the csrf token
          post(update_users_path, headers: { HTTP_COOKIE: headers["Set-Cookie"] }, params: { user: { enable_safe_mode: "true" } })

          assert_response(:forbidden)
          assert_match(/ActionController::InvalidAuthenticityToken/, css_select("p").first.content)
          assert_not(@user.reload.enable_safe_mode)
        end
      end
    end

    context("with bad api credentials while logged in") do
      setup do
        @user = create(:user)
        login_as(@user)
      end

      should("not log out the browser for an invalid api key") do
        get(posts_path(format: :json), params: { login: @user.name, api_key: "bad" })

        assert_response(:unauthorized)
        get(edit_users_path)

        assert_response(:success)
      end

      should("not log out the browser for a banned user's api key") do
        other = create(:user)
        key = create(:api_key, user: other)
        create(:ban, user: other)
        get(posts_path(format: :json), params: { login: other.name, api_key: key.key })

        assert_response(:forbidden)
        get(edit_users_path)

        assert_response(:success)
      end
    end

    context("on session cookie authentication") do
      should("succeed") do
        user = create(:user, password: "password")

        post(session_path, params: { session: { name: user.name, password: "password" } })
        get(edit_users_path)

        assert_response(:success)
      end
    end

    context("when the api limit is exceeded") do
      should("fail with a 429 error") do
        user = create(:user)
        post = create(:post, rating: "s", uploader: user)
        UserThrottle.any_instance.stubs(:throttled?).returns(true)

        put_auth(post_path(post), user, params: { post: { rating: "e" } })

        assert_response(:too_many_requests)
        assert_equal("s", post.reload.rating)
      end
    end

    context("when the user has an invalid username") do
      setup do
        @user = build(:user, name: "12345")
        @user.save(validate: false)
      end

      should("redirect for html requests") do
        get_auth(posts_path, @user, params: { format: :html })

        assert_redirected_to(new_user_name_change_request_path)
      end

      should("not redirect for json requests") do
        get_auth(posts_path, @user, params: { format: :json })

        assert_response(:success)
      end
    end

    context("when the user is banned") do
      setup do
        @user = create(:user)
        @user2 = create(:user)
        create(:ban, user: @user, duration: -1, reason: "Test")
        create(:ban, user: @user2, duration: 3, reason: "Test")
      end

      context("permanently") do
        should("return a 403 for html") do
          get_auth(posts_path, @user)

          assert_response(:forbidden)
        end

        should("return a 403 and the ban for json") do
          get_auth(posts_path, @user, params: { format: :json })

          assert_response(:forbidden)
          assert_equal("Account is permanently banned", @response.parsed_body["message"])
          assert_equal(@user.recent_ban.as_json, @response.parsed_body["ban"])
        end

        should("not allow acknowledging the ban") do
          get(acknowledge_bans_path(user_id: @user.signed_id(purpose: :acknowledge_ban), commit: "Acknowledge"))

          assert_response(:forbidden)
          assert_predicate(@user.reload, :is_banned?)
        end
      end

      context("temporarily") do
        should("return a 403 for html") do
          get_auth(posts_path, @user2)

          assert_response(:forbidden)
        end

        should("return a 403 and the ban for json") do
          get_auth(posts_path, @user2, params: { format: :json })

          assert_response(:forbidden)
          assert_equal("Account is banned for 3 days", @response.parsed_body["message"])
          assert_equal(@user2.recent_ban.as_json, @response.parsed_body["ban"])
        end

        should("not allow acknowledging the ban before it expires") do
          get(acknowledge_bans_path(user_id: @user2.signed_id(purpose: :acknowledge_ban), commit: "Acknowledge"))

          assert_response(:forbidden)
          assert_predicate(@user2.reload, :is_banned?)
        end

        should("allow acknowledging the ban after it expires") do
          travel_to(4.days.from_now) do
            get(acknowledge_bans_path(user_id: @user2.signed_id(purpose: :acknowledge_ban), commit: "Acknowledge"))

            assert_redirected_to(new_session_path)
          end
          assert_not(@user2.reload.is_banned?)
        end

        should("not automatically unban after the ban expires") do
          travel_to(4.days.from_now) do
            get_auth(posts_path, @user2)

            assert_redirected_to(acknowledge_bans_path(user_id: @user2.signed_id(purpose: :acknowledge_ban)))
          end
          assert_predicate(@user2.reload, :is_banned?)
        end
      end

      should("not allow acknowledging the ban if it no longer exists") do
        @user2.recent_ban.delete
        get(acknowledge_bans_path(user_id: @user2.signed_id(purpose: :acknowledge_ban), commit: "Acknowledge"))

        assert_response(:forbidden)
        assert_predicate(@user2.reload, :is_banned?)
      end
    end

    context("the only parameter") do
      setup do
        @user = create(:user)
        @mod = create(:moderator_user)
      end

      should("work") do
        get(user_path(@user), params: { only: "id", format: :json })

        assert_response(:success)
        assert_equal({ "id" => @user.id }, @response.parsed_body)
      end

      should("work with multiple attributes") do
        get(user_path(@user), params: { only: "id,name", format: :json })

        assert_response(:success)
        assert_equal({ "id" => @user.id, "name" => @user.name }, @response.parsed_body)
      end

      should("work with nested attributes") do
        @artist = create(:artist, linked_user: @user)
        get(user_path(@user), params: { only: "artists[id]", format: :json })

        assert_response(:success)
        assert_equal({ "artists" => [{ "id" => @artist.id }] }, @response.parsed_body)
      end

      should("work with multiple nested attributes") do
        @artist = create(:artist, linked_user: @user)
        @ban = create(:ban, user: @user)
        get(user_path(@user), params: { only: "artists[id,name],bans[id]", format: :json })

        assert_response(:success)
        assert_equal({ "artists" => [{ "id" => @artist.id, "name" => @artist.name }], "bans" => [{ "id" => @ban.id }] }, @response.parsed_body)
      end

      should("not reveal hidden relations") do
        @forum = create(:forum_topic, is_hidden: true, creator: @mod)
        @bur = create(:bulk_update_request, forum_topic: @forum, creator: @mod)
        get_auth(bulk_update_request_path(@bur), @user, params: { only: "forum_topic[id],creator[id]", format: :json })

        assert_response(:success)
        assert_equal({ "creator" => { "id" => @mod.id } }, @response.parsed_body)
      end

      should("not allow unspecified includes") do
        create(:private_message, to: @user)
        get_auth(user_path(@user), @user, params: { only: "private_messages[id]", format: :json })

        assert_response(:success)
        assert_equal({}, @response.parsed_body)
      end

      should("allow underscore") do
        get_auth(user_path(@user), @user, params: { only: "_", format: :json })

        assert_response(:success)
        assert_equal(@user.reload.as_json(user: @user), @response.parsed_body)
      end

      should("allow underscore and other includes") do
        @artist = create(:artist, linked_user: @user)
        get_auth(user_path(@user), @user, params: { only: "_,artists", format: :json })

        assert_response(:success)
        @user.reload

        assert_equal(@user.as_json(user: @user).merge({ "artists" => [@artist.as_json(user: @user)] }), @response.parsed_body)
      end
    end
  end
end
