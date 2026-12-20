# frozen_string_literal: true

class UserSession < ApplicationRecord
  IDLE_TIMEOUT = 7.days
  REMEMBER_TIMEOUT = 14.days
  MAX_ACTIVE = 50
  RETENTION = 30.days
  TOUCH_INTERVAL = 5.minutes
  USER_AGENT_LIMIT = 1024

  belongs_to_user(:user)
  has_many(:user_events, dependent: :nullify)

  scope(:active, -> { where(revoked_at: nil).where.gt(expires_at: Time.now) })

  module SearchMethods
    def search(params, user)
      q = super
      q = q.active unless params.key?(:is_active) || user.is_admin?
      q
    end

    def query_dsl
      super
        .field(:user_agent)
        .field(:revoked_reason)
        .custom(:ip_addr, ->(q, v) { q.where.inet_contains_or_equals(created_ip: v).or(q.where.inet_contains_or_equals(last_ip: v)) }, type: :inet)
        .custom(:is_active, ->(q, v) { v.to_s.truthy? ? q.active : q.where.not(id: q.active) })
        .association(:user)
    end
  end

  module LoginMethods
    def mint!(user, request:, remember:)
      secret = SecureRandom.urlsafe_base64(32)
      now = Time.now
      record = create!(
        user:          user,
        secret_digest: digest(secret),
        remember:      remember,
        user_agent:    Utf8.clean(request.user_agent.to_s).truncate(USER_AGENT_LIMIT),
        created_ip:    request.remote_ip,
        last_ip:       request.remote_ip,
        last_seen_at:  now,
        expires_at:    now + timeout_for(remember),
      )
      record.enforce_cap!
      [record, secret]
    end

    # doesn't check active?
    def authenticate(id, secret)
      return nil unless id.present? && secret.is_a?(String) && secret.present?
      record = find_by(id: id)
      return nil if record.nil?
      ActiveSupport::SecurityUtils.secure_compare(record.secret_digest, digest(secret)) ? record : nil
    end

    def revoke_all!(user, reason:, except: nil)
      q = active.where(user_id: user.id)
      q = q.where.not(id: except.id) if except
      q.update_all(revoked_at: Time.now, revoked_reason: reason)
    end

    def prune!
      without_timeout do
        cutoff = RETENTION.ago
        where.lt(revoked_at: cutoff).or(where.lt(expires_at: cutoff)).in_batches(load: false).delete_all
      end
    end

    def digest(secret)
      Digest::SHA256.hexdigest(secret)
    end

    def timeout_for(remember)
      remember ? REMEMBER_TIMEOUT : IDLE_TIMEOUT
    end
  end

  extend(SearchMethods)
  extend(LoginMethods)

  def active?
    revoked_at.nil? && expires_at > Time.now
  end

  def revoke!(reason)
    return if revoked_at.present?
    update_columns(revoked_at: Time.now, revoked_reason: reason)
  end

  def touch_activity!(request)
    now = Time.now
    update_columns(last_seen_at: now, last_ip: request.remote_ip, expires_at: now + self.class.timeout_for(remember))
  end

  def remember!
    update_columns(remember: true, expires_at: Time.now + REMEMBER_TIMEOUT)
  end

  # scripts logging in on every run would grow the list forever
  def enforce_cap!
    overflow = self.class.active.where(user_id: user_id).order(last_seen_at: :desc).offset(MAX_ACTIVE).pluck(:id)
    self.class.where(id: overflow).update_all(revoked_at: Time.now, revoked_reason: "cap") if overflow.any?
  end

  def device_label
    UserAgentLabel.for(user_agent)
  end
end
