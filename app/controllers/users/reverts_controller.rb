# frozen_string_literal: true

module Users
  class RevertsController < ApplicationController
    def new
      authorize(UserRevert)
      @user = User.find(params[:user_id])
    end

    openapi("Revert User Edits", "You must be Moderator+. Reverts the recent edits of a user.", tag: "Users") do
      param(:user_id, :integer, required: true)
      returns(204)
      errors(403, 404)
    end
    def create
      user = User.find(params[:user_id])
      revert = authorize(UserRevert.new(user.id, CurrentUser.user))
      revert.process
      respond_to do |format|
        format.html { redirect_to(user_path(user.id)) }
        format.json
      end
    end
  end
end
