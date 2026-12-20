# frozen_string_literal: true

module Users
  class EventsController < ApplicationController
    respond_to(:html, :json)

    openapi("Search User Events", "Logins, password changes and the like. You only see your own, unless you're Admin+.", login: true, tag: "Users") do
      search(UserEvent)
      returns([UserEvent])
      errors(403)
    end
    def index
      @user_events = authorize(UserEvent).html_includes(request, :user)
                                         .search_current(search_params(UserEvent))
                                         .paginate(params[:page], limit: params[:limit])
      respond_with(@user_events)
    end
  end
end
