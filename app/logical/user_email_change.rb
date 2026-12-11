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

    if User.authenticate(user.name, password).nil?
      user.errors.add(:base, "Password was incorrect")
    else
      user.validate_email_format = true
      user.email = new_email
      user.email_verified = false if AdminConfig.instance.enable_email_verification
      user.save

      if user.errors.empty?
        limiter.hit!
        if AdminConfig.instance.enable_email_verification
          Users::EmailConfirmationMailer.confirmation(user).deliver_now
        end
      end
    end
  end
end
