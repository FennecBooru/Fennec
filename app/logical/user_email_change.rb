# frozen_string_literal: true

class UserEmailChange
  attr_reader(:user, :password, :new_email)

  def initialize(user, new_email, password)
    @user = user
    @new_email = new_email
    @password = password
  end

  def process
    if user.is_banned?
      raise(::User::PrivilegeError, "Cannot change email while banned")
    end

    limiter = RateLimiter.new("email:#{user.id}", limit: 2, period: 24.hours)
    if limiter.throttled?
      user.errors.add(:base, "Email changed too recently")
      return
    end

    password_limiter = RateLimiter.new("email:password:#{user.id}", limit: 10, period: 1.hour)
    if password_limiter.throttled?
      user.errors.add(:base, "Too many failed attempts. Try again later.")
      return
    end

    if User.authenticate(user.name, password).nil?
      password_limiter.hit!
      user.errors.add(:base, "Password was incorrect")
    else
      password_limiter.reset!
      old_email = user.email
      user.validate_email_format = true
      user.email = new_email
      user.email_verified = false if AdminConfig.instance.enable_email_verification
      user.save

      if user.errors.empty?
        limiter.hit!
        Users::EmailChangeMailer.notice(user, old_email).deliver_later if old_email.present? && old_email != user.email
        if AdminConfig.instance.enable_email_verification
          user.send_email_confirmation
        end
      end
    end
  end
end
