# frozen_string_literal: true

# For mounted engines (GoodJob), which don't go through ApplicationController. Only the cookie login is checked, so api
# keys and oauth tokens never match
class AdminRouteConstraint
  def initialize(require_reauth: true)
    @require_reauth = require_reauth
  end

  def matches?(request)
    # local archives sign in without a session
    return true if LocalArchive.allowed?(request) && LocalArchive.owner.present?
    session = request.session
    user = User.find_by(id: session[:user_id]) if session[:user_id]
    return false unless user&.is_admin? && !user.is_banned?
    return false if SessionLoader.find_user_session(session, user).nil?
    return false if IpBan.is_banned?(request.remote_ip)
    !@require_reauth || SessionLoader.recently_authenticated?(session)
  end
end
