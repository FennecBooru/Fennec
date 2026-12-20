# frozen_string_literal: true

class IdempotencyToken < ApplicationRecord
  class Error < StandardError; end
  RESOURCE_TYPES = %w[Ban BulkUpdateRequest Comment PrivateMessage ForumPost ForumTopic NewsUpdate PostFlag StaffNote TagAlias TagImplication Ticket TicketMessage UserFeedback].freeze
  belongs_to_user(:user)
  before_validation(:set_expiry, if: -> { expires_at.nil? })
  validates(:resource_type, inclusion: { in: RESOURCE_TYPES })
  has_secure_token(:token, length: 64)

  scope(:available, -> { where(consumed_at: nil).where.gt(expires_at: Time.current) })
  scope(:expired, -> { where.lt(expires_at: Time.current) })
  scope(:used, -> { where.not(consumed_at: nil) })

  def self.prune!
    where(expires_at: ...1.day.ago).delete_all
  end

  def set_expiry
    self.expires_at = 2.hours.from_now
  end

  def consume!(type)
    with_lock do
      raise(Error, "idempotency token has already been consumed") unless consumed_at.nil?
      raise(Error, "idempotency token is expired") if expired?
      raise(Error, "idempotency token was not issued for this resource type") if type != resource_type

      update!(consumed_at: Time.current)
    end
  end

  def expired?
    expires_at <= Time.current
  end
end
