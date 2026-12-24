# frozen_string_literal: true

require("test_helper")

module Users
  class PasswordsControllerTest < ActionDispatch::IntegrationTest
    context("The user passwords controller") do
      setup do
        @user = create(:user)
      end

      context("edit action") do
        should("render") do
          get_auth(edit_user_password_path(@user), @user)

          assert_response(:success)
        end

        should("redirect anonymous users to the login page") do
          get(edit_user_password_path(@user))

          assert_redirected_to(new_session_path(url: edit_user_password_path(@user)))
        end
      end
    end
  end
end
