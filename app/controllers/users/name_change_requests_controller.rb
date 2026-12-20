# frozen_string_literal: true

module Users
  class NameChangeRequestsController < ApplicationController
    before_action(:requires_reauthentication, only: %i[new create])
    respond_to(:html, :json)

    openapi("Search User Name Change Requests", "You must be Moderator+.", login: true) do
      search(UserNameChangeRequest)
      returns([UserNameChangeRequest])
      errors(403)
    end
    def index
      @change_requests = authorize(UserNameChangeRequest).html_includes(request, :user, :approver)
                                                         .search_current(search_params(UserNameChangeRequest))
                                                         .paginate(params[:page], limit: params[:limit])
      respond_with(@change_requests)
    end

    openapi("Get User Name Change Request", "You must be the user or Janitor+.", login: true) do
      returns(UserNameChangeRequest)
      errors(403, 404)
    end
    def show
      @change_request = authorize(UserNameChangeRequest.find(params[:id]))
      respond_with(@change_request)
    end

    def new
      @change_request = authorize(UserNameChangeRequest.new_with_current(:user, permitted_attributes(UserNameChangeRequest)))
      respond_with(@change_request)
    end

    def create
      @change_request = authorize(UserNameChangeRequest.new_with_current(:user, permitted_attributes(UserNameChangeRequest)))
      @change_request.save

      if @change_request.valid?
        @change_request.approve!
        notice("Your name has been changed")
      end
      respond_with(@change_request)
    end
  end
end
