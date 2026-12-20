# frozen_string_literal: true

require("test_helper")

class OauthFlowTest < ActionDispatch::IntegrationTest
  REDIRECT_URI = "https://app.example/callback"

  def authorize_params(scope: "openid profile email posts:index")
    @verifier = SecureRandom.urlsafe_base64(48)
    challenge = Base64.urlsafe_encode64(Digest::SHA256.digest(@verifier), padding: false)
    { client_id: @app.uid, redirect_uri: REDIRECT_URI, response_type: "code", scope: scope, state: "xyz", nonce: "n0nce", code_challenge: challenge, code_challenge_method: "S256" }
  end

  # logs in, approves the consent screen, and exchanges the code for tokens
  def obtain_tokens(scope: "openid profile email posts:index")
    params = authorize_params(scope: scope)
    login_as(@user)
    get(oauth_authorization_path(params))

    assert_response(:success)
    post(oauth_authorization_path, params: params)

    assert_response(:redirect)
    location = URI.parse(response.location)
    query = Rack::Utils.parse_query(location.query)

    assert_equal("xyz", query["state"])
    delete(session_path)
    post(oauth_token_path, params: { grant_type: "authorization_code", code: query["code"], redirect_uri: REDIRECT_URI, client_id: @app.uid, client_secret: @secret, code_verifier: @verifier })

    assert_response(:success)
    response.parsed_body
  end

  def refresh(token)
    post(oauth_token_path, params: { grant_type: "refresh_token", refresh_token: token, client_id: @app.uid, client_secret: @secret })
  end

  def bearer(token)
    { "Authorization" => "Bearer #{token}" }
  end

  context("OAuth") do
    setup do
      stub_admin_config(:enable_oauth, true)
      @user = create(:user, email: "user@example.com")
      @app = create(:oauth_application, scopes: "openid profile email full posts:index")
      @secret = @app.plaintext_secret
    end

    should("issue tokens through the authorization code flow") do
      tokens = obtain_tokens

      assert_predicate(tokens["access_token"], :present?)
      assert_predicate(tokens["refresh_token"], :present?)
      id_token = JWT.decode(tokens["id_token"], nil, false).first

      assert_equal(@user.id.to_s, id_token["sub"])
      assert_equal("n0nce", id_token["nonce"])
      assert_equal(@app.uid, id_token["aud"])
    end

    should("return the user's claims from userinfo") do
      tokens = obtain_tokens
      get(oauth_userinfo_path, headers: bearer(tokens["access_token"]))

      assert_response(:success)
      assert_equal(@user.name, response.parsed_body["preferred_username"])
      assert_equal("user@example.com", response.parsed_body["email"])
      assert_equal(@user.level, response.parsed_body["level"])
    end

    should("leave out claims for scopes that weren't granted") do
      tokens = obtain_tokens(scope: "openid")
      get(oauth_userinfo_path, headers: bearer(tokens["access_token"]))

      assert_response(:success)
      assert_nil(response.parsed_body["email"])
      assert_nil(response.parsed_body["preferred_username"])
    end

    should("require PKCE for public clients") do
      @app.update!(confidential: false)
      login_as(@user)
      get(oauth_authorization_path(authorize_params.except(:code_challenge, :code_challenge_method)))

      assert_select("h1", "Authorization Failed")
    end

    should("reject unregistered redirect uris") do
      login_as(@user)
      get(oauth_authorization_path(authorize_params.merge(redirect_uri: "https://evil.example/")))

      assert_select("h1", "Authorization Failed")
    end

    should("reject scopes the application didn't register") do
      login_as(@user)
      get(oauth_authorization_path(authorize_params(scope: "openid posts:create")))

      assert_select("h1", "Authorization Failed")
    end

    should("send anonymous users to the login page") do
      get(oauth_authorization_path(authorize_params))

      assert_response(:redirect)
      assert(response.location.start_with?("http://www.example.com#{new_session_path}"))
    end

    context("using a token for the api") do
      should("allow routes in its scopes") do
        tokens = obtain_tokens
        get(posts_path(format: :json), headers: bearer(tokens["access_token"]))

        assert_response(:success)
      end

      should("reject routes outside its scopes") do
        tokens = obtain_tokens
        get(edit_users_path(format: :json), headers: bearer(tokens["access_token"]))

        assert_response(:forbidden)
      end

      should("allow any route with the full scope") do
        tokens = obtain_tokens(scope: "openid full")
        get(edit_users_path(format: :json), headers: bearer(tokens["access_token"]))

        assert_response(:success)
      end

      should("not allow managing api keys, even with the full scope") do
        tokens = obtain_tokens(scope: "openid full")

        assert_no_difference(-> { ApiKey.count }) do
          post(api_keys_path(format: :json), headers: bearer(tokens["access_token"]), params: { api_key: { name: "stolen" } })
        end
        assert_response(:forbidden)
      end

      should("reject invalid tokens") do
        get(posts_path(format: :json), headers: bearer("nope"))

        assert_response(:unauthorized)
      end

      should("reject tokens while the feature is disabled") do
        tokens = obtain_tokens
        stub_admin_config(:enable_oauth, false)
        get(posts_path(format: :json), headers: bearer(tokens["access_token"]))

        assert_response(:unauthorized)
      end

      should("reject tokens after the user is banned") do
        tokens = obtain_tokens
        create(:ban, user: @user)

        assert_equal(0, Doorkeeper::AccessToken.where(resource_owner_id: @user.id, revoked_at: nil).count)
        get(posts_path(format: :json), headers: bearer(tokens["access_token"]))

        assert_response(:unauthorized)
      end

      should("reject tokens after the owner loses the permission") do
        tokens = obtain_tokens
        @app.owner.update_columns(preferences: {})
        get(posts_path(format: :json), headers: bearer(tokens["access_token"]))

        assert_response(:unauthorized)
      end

      should("reject tokens after access is revoked") do
        tokens = obtain_tokens
        login_as(@user)
        delete(oauth_authorized_application_path(@app))
        delete(session_path)
        get(posts_path(format: :json), headers: bearer(tokens["access_token"]))

        assert_response(:unauthorized)
      end
    end

    context("refreshing a token") do
      should("rotate the refresh token") do
        tokens = obtain_tokens
        refresh(tokens["refresh_token"])

        assert_response(:success)
        assert_not_equal(tokens["refresh_token"], response.parsed_body["refresh_token"])
      end

      should("fail after the idle timeout") do
        tokens = obtain_tokens
        travel(31.days) { refresh(tokens["refresh_token"]) }

        assert_response(:bad_request)
      end

      should("fail after the user is banned") do
        tokens = obtain_tokens
        @user.update_columns(level: User::Levels::BANNED)
        refresh(tokens["refresh_token"])

        assert_response(:bad_request)
      end
    end

    should("not be reachable while the feature is disabled") do
      stub_admin_config(:enable_oauth, false)
      login_as(@user)
      get(oauth_authorization_path(authorize_params))

      assert_response(:not_found)
    end

    should("list and revoke connected applications") do
      obtain_tokens
      login_as(@user)
      get(oauth_authorized_applications_path)

      assert_response(:success)
      assert_select("td", text: @app.name)
      delete(oauth_authorized_application_path(@app))

      assert_equal(0, Doorkeeper::AccessToken.where(resource_owner_id: @user.id, revoked_at: nil).count)
    end

    should("prune tokens that can't be used") do
      tokens = obtain_tokens
      token = Doorkeeper::AccessToken.find_by(resource_owner_id: @user.id)
      OauthTokenPruneJob.perform_now

      assert(Doorkeeper::AccessToken.exists?(id: token.id))
      token.update_columns(created_at: 31.days.ago)
      OauthTokenPruneJob.perform_now

      assert_not(Doorkeeper::AccessToken.exists?(id: token.id))
      assert_predicate(tokens["access_token"], :present?)
    end
  end
end
