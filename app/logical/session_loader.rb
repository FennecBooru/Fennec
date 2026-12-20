# frozen_string_literal: true

require("base64")

class SessionLoader
  class AuthenticationFailure < StandardError
    # only failures of the cookie login log the browser out, api credentials can come from anyone
    def cookie_login?
      false
    end
  end

  class SessionInvalid < AuthenticationFailure
    def cookie_login?
      true
    end
  end

  class BannedError < AuthenticationFailure
    attr_reader(:ban)

    def initialize(ban, cookie_login: false)
      if ban.blank? || ban.expires_at.blank?
        super("Account is permanently banned")
      else
        super("Account is banned for #{ban.expire_days}")
      end
      @ban = ban
      @cookie_login = cookie_login
    end

    def cookie_login?
      @cookie_login
    end
  end

  REAUTH_WINDOW = 1.hour

  attr_reader(:session, :cookies, :request, :params)

  def self.recently_authenticated?(session)
    authenticated_at = Time.zone.parse(session[:last_authenticated_at].to_s)
    authenticated_at.present? && authenticated_at >= REAUTH_WINDOW.ago
  rescue ArgumentError
    false
  end

  def self.find_user_session(session, user)
    return nil if session[:ph] != user.password_token
    record = UserSession.authenticate(session[:sid], session[:sk])
    record if record&.user_id == user.id && record.active?
  end

  def initialize(request)
    @request = request
    @session = request.session
    @cookies = request.cookie_jar
    @params = request.parameters
  end

  def load
    CurrentUser.user = User.anonymous
    CurrentUser.ip_addr = request.remote_ip

    api_login = @api_login = has_api_authentication?
    if api_login
      load_session_for_api
    elsif session[:user_id]
      load_session_user
    elsif has_remember_token?
      load_remember_token
    end
    load_local_archive_owner if CurrentUser.user.is_anonymous?

    if CurrentUser.user.is_banned?
      raise(BannedError.new(CurrentUser.user.recent_ban, cookie_login: !api_login))
    end
    set_statement_timeout
    update_last_logged_in_at
    update_last_ip_addr
    set_time_zone
    set_safe_mode
    touch_user_session
    Fennec::Logger.initialize(CurrentUser.user)
  end

  def has_api_authentication?
    has_header_authentication? || has_param_authentication?
  end

  def has_header_authentication?
    request.authorization.present?
  end

  def has_param_authentication?
    params[:login].present? && params[:api_key].present? && params[:api_key].is_a?(String)
  end

  # Forms can't set headers, but a cross-site form can send login/api_key, so only trust those
  # without an Origin (non-browser clients) or from our own. "null" origins aren't trusted.
  def can_skip_forgery_protection?
    return true if has_header_authentication?
    has_param_authentication? && (request.origin.nil? || request.origin == request.base_url)
  end

  def has_remember_token?
    cookies.encrypted[:remember].present?
  end

  private

  def load_local_archive_owner
    owner = LocalArchive.owner if LocalArchive.allowed?(request)
    return if owner.nil?
    CurrentUser.user = owner
    request.env[LocalArchive::ENV_KEY] = true
  end

  def set_statement_timeout
    timeout = CurrentUser.user.statement_timeout
    timeout = 0 unless timeout.is_a?(Numeric) && timeout.finite? # Postgres: 0 means "no timeout", not Infinity
    ActiveRecord::Base.connection.execute("set statement_timeout = #{timeout.to_i}")
  end

  def load_remember_token
    sid, secret = SessionCreator.remember_verifier.verified(cookies.encrypted[:remember], purpose: "rbs").to_s.split(":", 2)
    record = UserSession.authenticate(sid, secret)
    unless record&.active?
      SessionCreator.clear_login(session, cookies)
      return
    end
    user = record.user
    CurrentUser.user = user
    CurrentUser.session = record
    session[:user_id] = user.id
    session[:ph] = user.password_token
    session[:sid] = record.id
    session[:sk] = secret
    RequestStore.store[:authentication_type] = :remember
  end

  def touch_user_session
    record = CurrentUser.session
    return if record.nil?
    return unless Cache.redis.set("user_session_touch:#{record.id}", "1", nx: true, ex: UserSession::TOUCH_INTERVAL.to_i)
    record.touch_activity!(request)
    SessionCreator.set_remember_cookie(cookies, record, session[:sk]) if record.remember && session[:sk].present?
  end

  def load_session_for_api
    return load_session_for_bearer if bearer_token.present?
    raise(AuthenticationFailure, "API keys are disabled") unless Feature.enabled?(:api_keys)
    # a key planted in a link or embed would run the visitor's browser as someone else
    if browser_load? || !api_format?
      raise(AuthenticationFailure, "API keys are only accepted on .json, .xml or .atom requests from API clients or fetch()")
    end
    if request.authorization
      authenticate_basic_auth
      RequestStore.store[:authentication_type] = :apikey
    elsif params[:login].present? && params[:api_key].present?
      authenticate_api_key(params[:login], params[:api_key])
      RequestStore.store[:authentication_type] = :apikey
    else
      raise(AuthenticationFailure)
    end
  end

  # navigations and subresource loads, fetch()/XHR send Sec-Fetch-Dest: empty
  def browser_load?
    dest = request.headers["Sec-Fetch-Dest"]
    request.headers["Sec-Fetch-Mode"] == "navigate" || (dest.present? && dest != "empty")
  end

  def api_format?
    format = request.format
    format.present? && (format.json? || format.xml? || format.atom?)
  end

  # CORS allows any origin, so a cross-site page can send credentials from a visitor's browser,
  # and that IP is the visitor's, not the credential owner's
  def attributable_ip?
    return true unless @api_login
    !request.headers["Sec-Fetch-Site"].in?(%w[cross-site same-site])
  end

  def bearer_token
    auth = request.authorization.to_s
    auth.split(" ", 2).last if auth.start_with?("Bearer ")
  end

  # OAuth access tokens, which work like an api key limited to the token's scopes
  def load_session_for_bearer
    raise(AuthenticationFailure, "OAuth is disabled") unless Feature.enabled?(:oauth)
    token = Doorkeeper::AccessToken.by_token(bearer_token)
    raise(AuthenticationFailure, "Invalid OAuth token") unless token&.accessible?
    user = User.find_by(id: token.resource_owner_id)
    raise(AuthenticationFailure, "Invalid OAuth token") if user.nil? || token.application&.authorization_denial_reason_for(user)
    raise(User::PrivilegeError) unless OauthScopes.permits?(token.scopes, request.params[:controller], request.params[:action])

    # Doorkeeper does this when it checks tokens itself
    token.revoke_previous_refresh_token!
    token.update_column(:last_used_at, Time.current) if token.last_used_at.nil? || token.last_used_at < 1.minute.ago
    CurrentUser.user = user
    RequestStore.store[:authentication_type] = :oauth
  end

  def authenticate_basic_auth
    scheme, value = request.authorization.split(" ", 2)
    raise(AuthenticationFailure, "Invalid authorization header") unless scheme.to_s.casecmp?("basic") && value.present?
    credentials = ::Base64.decode64(value).force_encoding(Encoding::UTF_8)
    raise(AuthenticationFailure, "Invalid authorization header") unless credentials.valid_encoding?
    login, api_key = credentials.split(":", 2)
    authenticate_api_key(login, api_key)
  end

  def authenticate_api_key(name, key)
    unless name.is_a?(String) && key.is_a?(String) && name.valid_encoding? && key.valid_encoding?
      raise(AuthenticationFailure, "Invalid API key")
    end
    user, api_key = User.find_by_normalized_name(name)&.authenticate_api_key(key)
    raise(AuthenticationFailure, "Invalid API key") if user.blank?
    update_api_key(api_key)
    raise(User::PrivilegeError) unless api_key.has_permission?(request.remote_ip, request.params[:controller], request.params[:action])
    CurrentUser.user = user
  end

  def load_session_user
    user = User.find_by(id: session[:user_id])
    raise(SessionInvalid) if user.nil?
    record = self.class.find_user_session(session, user)
    if record.nil?
      SessionCreator.clear_login(session, cookies)
      return
    end
    CurrentUser.user = user
    CurrentUser.session = record
    RequestStore.store[:authentication_type] = :user
  end

  def update_last_logged_in_at
    return if CurrentUser.user.is_anonymous?
    return if CurrentUser.last_logged_in_at && CurrentUser.last_logged_in_at > 1.week.ago
    CurrentUser.user.update_attribute(:last_logged_in_at, Time.now)
  end

  def update_last_ip_addr
    return if CurrentUser.user.is_anonymous?
    return if CurrentUser.user.last_ip_addr == request.remote_ip
    return unless attributable_ip?
    CurrentUser.user.update_attribute(:last_ip_addr, request.remote_ip)
  end

  def update_api_key(api_key)
    api_key.increment!(:uses, touch: :last_used_at)
    api_key.update!(last_ip_address: request.remote_ip)
    Reports.log_api_key_usage(api_key.id, request.params[:controller], request.params[:action], request.request_method, request.fullpath, request.remote_ip)
  end

  def set_time_zone
    Time.zone = CurrentUser.user.time_zone
  end

  def set_safe_mode
    safe_mode = AdminConfig.instance.safe_mode? || params[:safe_mode].to_s.truthy? || CurrentUser.user.enable_safe_mode?
    CurrentUser.safe_mode = safe_mode
  end
end
