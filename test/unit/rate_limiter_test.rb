# frozen_string_literal: true

require("test_helper")

class RateLimiterTest < ActiveSupport::TestCase
  context("throttle!") do
    should("allow up to the limit") do
      results = Array.new(4) { RateLimiter.throttle!("test", limit: 3, period: 1.minute) }

      assert_equal([false, false, false, true], results)
    end

    should("not let concurrent requests past the limit") do
      results = Array.new(10) { Thread.new { RateLimiter.throttle!("test", limit: 3, period: 1.minute) } }.map(&:value)

      assert_equal(3, results.count(false))
    end

    should("reset after the period") do
      2.times { RateLimiter.throttle!("test", limit: 2, period: 1.minute) }

      assert(RateLimiter.throttle!("test", limit: 2, period: 1.minute))
      travel(2.minutes) do
        assert_not(RateLimiter.throttle!("test", limit: 2, period: 1.minute))
      end
    end
  end

  context("a limiter with a lockout") do
    setup do
      @limiter = RateLimiter.new("test", limit: 2, period: 1.minute, lockout: 1.hour)
    end

    should("only count hits") do
      assert_not(@limiter.throttled?)
      @limiter.hit!

      assert_not(@limiter.throttled?)
      @limiter.hit!

      assert_predicate(@limiter, :throttled?)
    end

    should("stay locked out after the window") do
      2.times { @limiter.hit! }

      travel(2.minutes) do
        assert_predicate(@limiter, :throttled?)
      end
      travel(2.hours) do
        assert_not(@limiter.throttled?)
      end
    end

    should("clear on reset!") do
      2.times { @limiter.hit! }
      @limiter.reset!

      assert_not(@limiter.throttled?)
    end
  end
end
