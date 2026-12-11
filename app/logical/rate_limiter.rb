# frozen_string_literal: true

# Fixed-window limiter using atomic cache increments. The window starts at the first hit and isn't extended by later
# ones. With a lockout, reaching the limit blocks for that long instead of until the window ends.
#
# Use throttle! when every attempt counts. When only failures or successes count, check throttled? first and hit!
# after.
class RateLimiter
  attr_reader(:limit, :period, :lockout)

  # true if the request should be rejected. Admission is based on the count returned by the increment rather than a
  # separate read, so concurrent requests can't all get through. Rejected attempts still count.
  def self.throttle!(key, limit:, period:, lockout: nil, amount: 1)
    limiter = new(key, limit: limit, period: period, lockout: lockout)
    return true if limiter.locked_out?
    limiter.hit!(amount) - amount >= limit
  end

  def initialize(key, limit:, period:, lockout: nil)
    @key = "throttle:#{key}"
    @limit = limit
    @period = period
    @lockout = lockout
  end

  def throttled?
    return true if locked_out?
    Cache.fetch(@key, raw: true).to_i >= limit
  end

  def locked_out?
    lockout.present? && Cache.fetch(lockout_key).present?
  end

  # returns the count in the current window, only the hit that crosses the limit starts the lockout
  def hit!(amount = 1)
    count = Cache.increment(@key, amount, expires_in: period).to_i
    Cache.write(lockout_key, true, expires_in: lockout) if lockout && count >= limit && count - amount < limit
    count
  end

  def reset!
    Cache.delete(@key)
    Cache.delete(lockout_key)
  end

  private

  def lockout_key
    "#{@key}:lockout"
  end
end
