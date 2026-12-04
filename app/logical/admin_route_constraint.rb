# frozen_string_literal: true

class AdminRouteConstraint
  def matches?(request)
    session = request.session
    user = User.find_by(id: session[:user_id]) if session[:user_id]
    return false unless user&.is_admin?
    SessionLoader.find_user_session(session, user).present?
  end
end
