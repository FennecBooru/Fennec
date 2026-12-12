# frozen_string_literal: true

class Ban < ApplicationRecord
  # privileges a ban takes away, they aren't given back when it ends
  REVOKED_USER_FLAGS = %i[can_approve_posts unrestricted_uploads can_upload_in_progress can_manage_aibur allow_dmail_api can_manage_oauth_applications].freeze

  MAX_DURATION_DAYS = 36_500

  attr_accessor(:is_permaban)

  before_validation(:initialize_permaban, on: %i[update create])
  before_create(:create_feedback)
  after_create(:update_user_on_create)
  belongs_to_user(:user)
  belongs_to_user(:creator, ip: true, clone: :updater)
  belongs_to_user(:updater, ip: true)
  resolvable(:destroyer)
  soft_deletable
  validate(:user_is_inferior)
  validates(:reason, presence: true)
  validates(:duration, presence: true, on: :create)
  validates(:duration, numericality: { less_than_or_equal_to: MAX_DURATION_DAYS }, allow_nil: true)
  validates(:reason, length: { minimum: 1, maximum: -> { AdminConfig.instance.user_feedback_max_size } })

  scope(:unexpired, -> { where(expires_at: nil).or(where.gt(expires_at: Time.now)) })
  scope(:expired, -> { where.not(expires_at: nil).or(where.lte(expires_at: Time.now)) })

  modactions(:ban)
    .add(:create, :creator, on: :create) { { duration: duration, reason: reason, user_id: user_id } }
    .add(:update, :updater, on: :update, unless: -> { saved_change_to_is_deleted? }) do
      { user_id: user_id }
        .tap { |h| h.merge!({ expires_at: expires_at&.iso8601, old_expires_at: expires_at_before_last_save&.iso8601 }) if saved_change_to_expires_at? }
        .tap { |h| h.merge!({ reason: reason, old_reason: reason_before_last_save }) if saved_change_to_reason? }
    end
    .add(:delete, :updater, on: :update, if: -> { saved_change_to_is_deleted? && is_deleted? }) { { user_id: user_id } }
    .add(:undelete, :updater, on: :update, if: -> { saved_change_to_is_deleted? && !is_deleted? }) { { user_id: user_id } }
    .add(:destroy, :destroyer, on: :destroy) { { user_id: user_id } }

  def self.is_banned?(user)
    active.unexpired.for_user(user).exists?
  end

  module SearchMethods
    def search(params, user, visible: true)
      q = super.if(params[:expired], -> { expired }).else(-> { unexpired })
      q = q.if(!params[:include_deleted]&.truthy? && %i[id is_deleted].none? { |key| params.key?(key) }, -> { active })
      q
    end

    def query_dsl
      super
        .field(:reason_matches, :reason)
        .field(:is_deleted)
        .field(:ip_addr, :creator_ip_addr)
        .association(:creator)
        .association(:user)
    end

    def apply_order(params)
      order_with({
        expires_at:      -> { order(arel(:expires_at).desc.nulls_last) },
        expires_at_asc:  -> { order(arel(:expires_at).asc.nulls_last) },
        expires_at_desc: -> { order(arel(:expires_at).desc.nulls_last) },
      }, params[:order])
    end
  end

  extend(SearchMethods)

  def initialize_permaban
    if is_permaban.to_s.truthy?
      self.duration = -1
    end
  end

  def destroyable_by?(destroyer)
    destroyer.is_admin? || destroyer == creator
  end

  def user_is_inferior
    if user
      if user.is_admin?
        errors.add(:base, "You can never ban an admin.")
        false
      elsif user.is_moderator? && creator.is_admin?
        true
      elsif user.is_moderator?
        errors.add(:base, "Only admins can ban moderators.")
        false
      elsif creator.is_admin? || creator.is_moderator? # rubocop:disable Lint/DuplicateBranch
        true
      else
        errors.add(:base, "No one else can ban.")
        false
      end
    end
  end

  def update_user_on_create
    user.ban!(creator)
    user.revoke_oauth_credentials!
    revoke_user_flags
  end

  def revoke_user_flags
    revoked = REVOKED_USER_FLAGS.select { |flag| user.send("#{flag}?") }
    return if revoked.empty?
    revoked.each { |flag| user.send("#{flag}=", false) }
    user.save(validate: false)
    removed = UserAdminEdit::PREFERENCES.select { |pref| revoked.include?(pref.flag) }.map(&:description)
    ModAction.log!(creator, :user_flags_change, user, user_id: user.id, added: [], removed: removed)
  end

  def user_name
    return if user_id.blank?
    if association(:user).loaded?
      user.name
    end
    User.id_to_name(user_id)
  end

  def user_name=(username)
    self.user_id = User.name_to_id(username)
  end

  # A blank duration leaves expires_at untouched, so editing other fields (e.g. reason) on an
  # existing ban doesn't silently shift its expiration.
  def duration=(dur)
    return if dur.blank?
    dur = dur.to_i
    # any negative value is permanent
    dur = -1 if dur < 0
    if dur < 0
      self.expires_at = nil
    elsif dur <= MAX_DURATION_DAYS # larger values fail validation, this avoids overflowing the timestamp
      self.expires_at = dur.days.from_now
    end
    @duration = dur
  end

  attr_reader(:duration)

  def humanized_duration
    return "permanent" if expires_at.nil?
    ApplicationController.helpers.distance_of_time_in_words(created_at, expires_at)
  end

  def humanized_expiration
    return "never" if expires_at.nil?
    ApplicationController.helpers.compact_time(expires_at)
  end

  def expire_days
    return "never" if expires_at.nil?
    Helpers.time_ago_in_words(expires_at)
  end

  def expire_days_tagged
    return Helpers.tag.em(Helpers.tag.time("never")) if expires_at.nil?
    Helpers.time_ago_in_words_tagged(expires_at)
  end

  def expired?
    !expires_at.nil? && expires_at < Time.now
  end

  def create_feedback
    return unless Feature.enabled?(:user_feedback)
    time = expires_at.nil? ? "permanently" : "for #{humanized_duration}"
    user.feedback.create!(category: "negative", body: "Banned #{time}: #{reason}", creator: creator)
  end

  def self.available_includes
    %i[creator user]
  end
end
