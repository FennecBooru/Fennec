# frozen_string_literal: true

class SessionCreator
  class AuthTypeError < StandardError; end
  AUTH_TYPES = %w[login reauthenticate].freeze
  # sid/sk are the UserSession id and secret
  LOGIN_KEYS = %i[user_id ph sid sk last_authenticated_at].freeze
  REMEMBER_DURATION = 14.days
  attr_reader(:session, :cookies, :name, :password, :ip_addr, :remember, :secure, :request)

  def self.remember_verifier
    ActiveSupport::MessageVerifier.new(Fennec.config.remember_key, serializer: JSON, digest: "SHA256")
  end

  def self.set_remember_cookie(cookies, user_session, secret)
    cookies.encrypted[:remember] = {
      value:     remember_verifier.generate("#{user_session.id}:#{secret}", purpose: "rbs", expires_in: REMEMBER_DURATION),
      expires:   Time.now + REMEMBER_DURATION,
      httponly:  true,
      same_site: :lax,
      secure:    Rails.env.production?,
    }
  end

  # doesn't revoke the row
  def self.clear_login(session, cookies)
    LOGIN_KEYS.each { |key| session.delete(key) }
    cookies.delete(:remember)
  end

  def initialize(session, cookies, name, password, ip_addr, request, remember: false, secure: false)
    @session = session
    @cookies = cookies
    @name = name
    @password = password
    @ip_addr = ip_addr
    @remember = remember.to_s.truthy?
    @secure = secure
    @request = request
  end

  def authenticate(type = :login)
    raise(AuthTypeError, "Invalid authentication type: #{type}") unless AUTH_TYPES.include?(type.to_s)
    user = User.find_by_normalized_name(name)
    if User.authenticate(name, password)
      process_login(user, type)
      user
    else
      UserEvent.create_from_request!(user, :"failed_#{type}", request) if user.present?
      nil
    end
  end

  def verify_mfa(user, code, type = :login)
    raise(AuthTypeError, "Invalid authentication type: #{type}") unless AUTH_TYPES.include?(type.to_s)
    if user.mfa&.verify(code)
      process_login(user, type, mfa: true)
      user
    elsif user.verify_backup_code(code)
      process_login(user, type, mfa: true, backup: true)
      user
    else
      UserEvent.create_from_request!(user, :"mfa_failed_#{type}", request)
      nil
    end
  end

  def verify_passkey(user, credential_response, signed_challenge, type = :login)
    raise(AuthTypeError, "Invalid authentication type: #{type}") unless AUTH_TYPES.include?(type.to_s)
    if user.verify_passkey(credential_response, signed_challenge)
      process_login(user, type, mfa: true, passkey: true)
      user
    else
      UserEvent.create_from_request!(user, :"passkey_failed_#{type}", request)
      nil
    end
  end

  def process_login(user, type = :login, mfa: false, backup: false, passkey: false)
    raise(AuthTypeError, "Invalid authentication type: #{type}") unless AUTH_TYPES.include?(type.to_s)
    if user.is_banned?
      UserEvent.create_from_request!(user, :banned_login, request)
    elsif !mfa && user.two_factor_enabled?
      UserEvent.create_from_request!(user, :"mfa_#{type}_pending_verification", request)
      return
    end

    establish(user)
    unless user.is_banned?
      update = { last_ip_addr: ip_addr, last_logged_in_at: Time.now }
      if mfa
        update[:mfa_last_used_at] = Time.now
        method =
          if backup
            "backup_code"
          elsif passkey
            "passkey"
          else
            "mfa"
          end
        UserEvent.create_from_request!(user, :"#{method}_#{type}", request)
      else
        UserEvent.create_from_request!(user, type, request)
      end
      user.update_columns(**update)
    end
    PendingAccountLink.finalize!(session, user, request: request, category: :linked_account_connect)
  end

  # reauthenticating keeps the current row, anything else starts a new one
  def establish(user)
    current = UserSession.authenticate(session[:sid], session[:sk])
    if current&.active? && current.user_id == user.id
      session[:last_authenticated_at] = Time.now.utc.to_s
      session[:ph] = user.password_token
      if remember && !current.remember
        current.remember!
        self.class.set_remember_cookie(cookies, current, session[:sk])
      end
      CurrentUser.session = current
      return current
    end

    current&.revoke!("logout")
    self.class.clear_login(session, cookies)
    request.session_options[:renew] = true

    record, secret = UserSession.mint!(user, request: request, remember: remember)
    session[:user_id] = user.id
    session[:ph] = user.password_token
    session[:last_authenticated_at] = Time.now.utc.to_s
    session[:sid] = record.id
    session[:sk] = secret
    self.class.set_remember_cookie(cookies, record, secret) if remember
    CurrentUser.session = record
    record
  end
end
