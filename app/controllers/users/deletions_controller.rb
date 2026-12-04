# frozen_string_literal: true

module Users
  class DeletionsController < ApplicationController
    before_action(:requires_reauthentication)

    def show
      authorize(UserDeletion.new(CurrentUser.user, nil, request))
    end

    def destroy
      deletion = authorize(UserDeletion.new(CurrentUser.user, params[:password], request))
      deletion.delete!
      SessionCreator.clear_login(session, cookies)
      redirect_to(posts_path, notice: "You are now logged out")
    rescue UserDeletion::ValidationError => e
      render_expected_error(400, e)
    end
  end
end
