# frozen_string_literal: true

module Users
  class PasswordsController < ApplicationController
    before_action(:logged_in_only)

    def edit
      @user = CurrentUser.user
    end
  end
end
