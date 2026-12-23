# frozen_string_literal: true

class SessionsController < ApplicationController
  def new
    @user = User.new(name: params[:name].presence)
  end

  def create
    sparams = params.fetch(:session, {}).slice(:url, :name, :password, :remember, :type)
    # only failed logins count
    limiter = RateLimiter.new("login:#{request.remote_ip}", limit: 15, period: 6.hours, lockout: 12.hours)
    if limiter.throttled?
      Fennec::Logger.add_attributes("user.login" => "rate_limited")
      return redirect_to(new_session_path, notice: "Username/Password was incorrect")
    end
    account_limiter = account_limiter_for(sparams[:name])
    return if account_limiter&.throttled? && !known_ip?(User.find_by_normalized_name(sparams[:name])) && reject_throttled_account?(sparams[:url])

    session_creator = SessionCreator.new(session, cookies, sparams[:name], sparams[:password], request.remote_ip, request, remember: sparams[:remember], secure: request.ssl?)

    @type = sparams[:type].presence || "login"
    if (@user = session_creator.authenticate(@type))
      account_limiter&.reset!
      @url = url_from(sparams[:url]) || posts_path
      if @user&.two_factor_enabled?
        @remember = sparams[:remember]
        prepare_confirm_mfa(@user)
        render(:confirm_mfa)
      else
        Fennec::Logger.add_attributes("user.login" => "success")
        redirect_to(@url)
      end
    else
      limiter.hit!
      account_limiter&.hit!
      Fennec::Logger.add_attributes("user.login" => "fail")
      redirect_back_or_to(new_session_path, notice: "Username/Password was incorrect")
    end
  end

  def destroy
    CurrentUser.session&.revoke!("logout")
    SessionCreator.clear_login(session, cookies)
    UserEvent.create_from_request!(CurrentUser.user, :logout, request)
    redirect_to(posts_path, notice: "You are now logged out")
  end

  def confirm_password
  end

  def verify_mfa
    @user = User.find_signed!(params.dig(:mfa, :user_id), purpose: :verify_mfa)
    @url = params.dig(:mfa, :url).presence || posts_path
    @type = params.dig(:mfa, :type).presence || "login"
    limiter = mfa_limiter_for(@user)
    return render_mfa_throttled if limiter.throttled? && !known_ip?(@user)

    session_creator = SessionCreator.new(session, cookies, nil, nil, request.remote_ip, request, remember: params.dig(:mfa, :remember), secure: request.ssl?)

    if session_creator.verify_mfa(@user, params.dig(:mfa, :code), @type)
      limiter.reset!
      @url = url_from(@url) || posts_path
      redirect_to(@url)
    else
      limiter.hit!
      (@user.mfa || @user).errors.add(:code, "is incorrect")
      prepare_confirm_mfa(@user)
      render(:confirm_mfa)
    end
  end

  def verify_passkey
    @user = User.find_signed!(params.dig(:passkey, :user_id), purpose: :verify_mfa)
    @url = params.dig(:passkey, :url).presence || posts_path
    @type = params.dig(:passkey, :type).presence || "login"
    limiter = mfa_limiter_for(@user)
    return render_mfa_throttled if limiter.throttled? && !known_ip?(@user)

    session_creator = SessionCreator.new(session, cookies, nil, nil, request.remote_ip, request, remember: params.dig(:passkey, :remember), secure: request.ssl?)
    credential = JSON.parse(params.dig(:passkey, :credential).presence || "null")

    if credential && session_creator.verify_passkey(@user, credential, params.dig(:passkey, :signed_challenge), @type)
      limiter.reset!
      @url = url_from(@url) || posts_path
      redirect_to(@url)
    else
      limiter.hit!
      @user.errors.add(:base, "Passkey verification failed")
      prepare_confirm_mfa(@user)
      render(:confirm_mfa)
    end
  rescue JSON::ParserError
    limiter.hit!
    @user.errors.add(:base, "Passkey verification failed")
    prepare_confirm_mfa(@user)
    render(:confirm_mfa)
  end

  private

  # spread across many ips, guessing is still limited per account. Names that don't exist count too, so this doesn't
  # reveal which do
  def account_limiter_for(name)
    normalized = User.normalize_name(name)
    return nil if normalized.blank? || normalized.length > 20
    RateLimiter.new("login:account:#{normalized}", limit: 20, period: 1.hour)
  end

  # per account, since a password login hands out a new signed user_id each time
  def mfa_limiter_for(user)
    RateLimiter.new("mfa:#{user.id}", limit: 10, period: 1.hour)
  end

  def render_mfa_throttled
    Fennec::Logger.add_attributes("user.login" => "mfa_rate_limited")
    @user.errors.add(:base, "Too many failed attempts. Try again later.")
    prepare_confirm_mfa(@user)
    render(:confirm_mfa)
  end

  # so someone else failing logins can't lock the owner out from where they usually log in
  def known_ip?(user)
    return false if user.nil?
    ip = IPAddr.new(request.remote_ip).native.to_s
    user.last_ip_addr.to_s == ip || UserSession.where(user_id: user.id).where(created_ip: ip).or(UserSession.where(user_id: user.id, last_ip: ip)).exists?
  rescue IPAddr::Error
    false
  end

  # renders the rejection and returns true, unless a captcha was solved
  def reject_throttled_account?(url)
    if Turnstile.enabled?
      return false if Turnstile.verify(params["cf-turnstile-response"], action: "login", remote_ip: request.remote_ip)
      Fennec::Logger.add_attributes("user.login" => "captcha_required")
      redirect_to(new_session_path(url: url, captcha: 1), notice: "Too many failed login attempts for this account. Complete the captcha and try again.")
    else
      Fennec::Logger.add_attributes("user.login" => "account_rate_limited")
      redirect_to(new_session_path, notice: "Too many failed login attempts for this account. Try again later.")
    end
    true
  end
end
