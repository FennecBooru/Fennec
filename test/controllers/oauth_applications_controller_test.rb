# frozen_string_literal: true

require("test_helper")

class OauthApplicationsControllerTest < ActionDispatch::IntegrationTest
  context("The oauth applications controller") do
    setup do
      stub_admin_config(:enable_oauth, true)
      @user = create(:user, can_manage_oauth_applications: true)
      @params = { oauth_application: { name: "Test App", redirect_uri: "https://app.example/callback", confidential: "true", scopes: %w[openid profile posts:index] } }
    end

    context("create action") do
      should("create an application and show the secret once") do
        assert_difference(-> { OauthApplication.count }, 1) do
          post_auth(oauth_applications_path, @user, params: @params)
        end

        app = OauthApplication.last

        assert_response(:success)
        assert_equal(@user, app.owner)
        assert_equal(%w[openid profile posts:index], app.scope_list)
        # stored hashed
        secret = css_select("code").map(&:text).find { |text| app.secret_matches?(text) }

        assert_not_nil(secret)
        assert_not_equal(secret, app.secret)
      end

      should("reject users without the permission") do
        post_auth(oauth_applications_path, create(:user), params: @params)

        assert_response(:forbidden)
      end

      should("reject invalid scopes") do
        @params[:oauth_application][:scopes] = %w[openid nope:nope]

        assert_no_difference(-> { OauthApplication.count }) do
          post_auth(oauth_applications_path, @user, params: @params)
        end
      end

      should("reject oauth controllers as scopes") do
        assert_not_includes(OauthScopes.list, "oauth_applications:create")
        assert_not(OauthScopes.list.any? { |scope| scope.start_with?("doorkeeper/") })
      end

      should("enforce the application limit") do
        stub_admin_config(:oauth_application_limit, 1)
        create(:oauth_application, owner: @user)

        assert_no_difference(-> { OauthApplication.count }) do
          post_auth(oauth_applications_path, @user, params: @params)
        end
      end

      should("not work while the feature is disabled") do
        stub_admin_config(:enable_oauth, false)

        assert_no_difference(-> { OauthApplication.count }) do
          post_auth(oauth_applications_path, @user, params: @params)
        end
      end
    end

    context("show action") do
      setup do
        @app = create(:oauth_application, owner: @user)
      end

      should("render for the owner") do
        get_auth(oauth_application_path(@app), @user)

        assert_response(:success)
      end

      should("not render for other users") do
        get_auth(oauth_application_path(@app), create(:user))

        assert_response(:forbidden)
      end

      should("render for admins") do
        get_auth(oauth_application_path(@app), create(:admin_user))

        assert_response(:success)
      end
    end

    context("new and edit actions") do
      should("render") do
        get_auth(new_oauth_application_path, @user)

        assert_response(:success)
        get(edit_oauth_application_path(create(:oauth_application, owner: @user)))

        assert_response(:success)
      end
    end

    context("index action") do
      should("only list the user's own applications") do
        mine = create(:oauth_application, owner: @user)
        other = create(:oauth_application, owner: create(:user, can_manage_oauth_applications: true))
        get_auth(oauth_applications_path, @user)

        assert_response(:success)
        assert_select("a[href=?]", oauth_application_path(mine))
        assert_select("a[href=?]", oauth_application_path(other), count: 0)
      end
    end

    context("update action") do
      should("not let the owner edit after losing the permission") do
        app = create(:oauth_application, owner: @user)
        @user.update_columns(preferences: {})
        put_auth(oauth_application_path(app), @user, params: { oauth_application: { name: "Renamed" } })

        assert_response(:forbidden)
        assert_not_equal("Renamed", app.reload.name)
      end
    end

    context("regenerate_secret action") do
      should("replace the secret") do
        app = create(:oauth_application, owner: @user)
        old = app.secret
        post_auth(regenerate_secret_oauth_application_path(app), @user)

        assert_response(:success)
        assert_not_equal(old, app.reload.secret)
      end
    end
  end
end
