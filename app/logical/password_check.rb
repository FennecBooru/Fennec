# frozen_string_literal: true

# Checks the current password of someone that's already signed in. Failed attempts are limited per account, shared
# between everything that asks for the password.
module PasswordCheck
  def self.limiter_for(user)
    RateLimiter.new("password:#{user.id}", limit: 10, period: 1.hour)
  end

  # returns why the password was rejected, nil if it's correct
  def self.error_for(user, password)
    limiter = limiter_for(user)
    return "Too many failed attempts. Try again later." if limiter.throttled?

    if User.authenticate(user.name, password.to_s)
      limiter.reset!
      nil
    else
      limiter.hit!
      "Password is incorrect"
    end
  end
end
