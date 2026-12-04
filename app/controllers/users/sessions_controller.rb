# frozen_string_literal: true

module Users
  class SessionsController < ApplicationController
    before_action(:block_apikey_authentication)
    before_action(:requires_reauthentication)
    respond_to(:html, :json)

    def index
      @user_sessions = authorize(UserSession).includes(:user)
                                             .search_current(search_params(UserSession))
                                             .paginate(params[:page], limit: params[:limit])
      @current_session = CurrentUser.session
      respond_with(@user_sessions)
    end

    def destroy
      @user_session = authorize(UserSession.find(params[:id]))
      return render_expected_error(422, "Log out to end the current session") if @user_session.id == CurrentUser.session&.id
      @user_session.revoke!(@user_session.user_id == CurrentUser.id ? "user" : "staff")
      notice("Session revoked")
      respond_with(@user_session, location: user_sessions_path)
    end

    def revoke_others
      authorize(UserSession)
      count = UserSession.revoke_all!(CurrentUser.user, reason: "others", except: CurrentUser.session)
      notice("Logged out #{count} other #{'session'.pluralize(count)}")
      respond_to do |format|
        format.html { redirect_to(user_sessions_path) }
        format.json { head(:no_content) }
      end
    end
  end
end
