# frozen_string_literal: true

require("test_helper")

class AdminRouteConstraintTest < ActionDispatch::IntegrationTest
  context("The good_job dashboard") do
    setup do
      @admin = create(:admin_user)
    end

    should("be reachable by an admin who logged in recently") do
      login_as(@admin)
      get("/good_job")

      assert_not_equal(404, response.status)
      assert_not(response.location.to_s.include?(confirm_password_session_path))
    end

    should("ask admins to confirm their password after the reauth window") do
      login_as(@admin)
      travel(2.hours) do
        get("/good_job/jobs")

        assert_redirected_to(confirm_password_session_path(url: "/good_job/jobs"))
      end
    end

    should("not be reachable by other users") do
      login_as(create(:moderator_user))
      get("/good_job")

      assert_response(:not_found)
    end

    should("not be reachable from a banned ip") do
      login_as(@admin)
      IpBan.stubs(:is_banned?).returns(true)
      get("/good_job")

      assert_response(:not_found)
    end

    should("not be reachable with an api key") do
      key = create(:api_key, user: @admin)
      get("/good_job", headers: { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials(@admin.name, key.key), "Accept" => "application/json" })

      assert_response(:not_found)
    end
  end

  context("requires_reauthentication") do
    should("not use another user's cookie login") do
      login_as(create(:user))
      other = create(:user, created_at: 2.weeks.ago)
      key = create(:api_key, user: other)
      get(users_deletion_path, headers: { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials(other.name, key.key), "Accept" => "application/json" })

      assert_response(:redirect)
      assert_includes(response.location, confirm_password_session_path)
    end
  end
end
