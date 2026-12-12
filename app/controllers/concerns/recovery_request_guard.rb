# frozen_string_literal: true

# Limits for the public account recovery forms (password reset, login reminder). Both email the same address, so they
# share one budget
module RecoveryRequestGuard
  extend(ActiveSupport::Concern)

  GENERIC_NOTICE = "If your email was on file, an email has been sent your way. It should arrive within the next few minutes. Make sure to check your spam folder."

  private

  # :rejected means it already redirected, :dropped means show the generic notice without sending anything.
  # The ip limit also counts captcha failures, so bots can't make us hammer turnstile. The email limit comes after the
  # captcha so bots can't use up the owner's budget, and drops silently so it doesn't reveal which emails are on file
  def throttle_recovery_request(email, redirect_path, action)
    if RateLimiter.throttle!("account_recovery:#{request.remote_ip}", limit: 5, period: 1.hour)
      Fennec::Logger.add_attributes("user.#{action}" => "rate_limited")
      redirect_to(redirect_path, notice: "Too many requests. Try again later.")
      return :rejected
    end

    if Turnstile.enabled? && !Turnstile.verify(params["cf-turnstile-response"], action: action, remote_ip: request.remote_ip)
      Fennec::Logger.add_attributes("user.#{action}" => "captcha_failed")
      redirect_to(redirect_path, notice: "Captcha verification failed, please try again")
      return :rejected
    end

    normalized = email.to_s.strip.downcase
    if normalized.present? && normalized.length <= 100 && RateLimiter.throttle!("account_recovery:email:#{normalized}", limit: 3, period: 1.hour)
      Fennec::Logger.add_attributes("user.#{action}" => "email_rate_limited")
      return :dropped
    end

    :allowed
  end
end
