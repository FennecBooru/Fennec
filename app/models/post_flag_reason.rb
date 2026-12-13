# frozen_string_literal: true

class PostFlagReason < ApplicationRecord
  include(Reorderable)

  belongs_to_user(:creator, ip: true, clones: :updater)
  belongs_to_user(:updater, ip: true)
  resolvable(:destroyer)
  validates(:name, presence: true, length: { maximum: 50 }, uniqueness: true, format: { with: /\A[a-z0-9_]+\z/, message: "can only contain lowercase letters, numbers, and underscores" }, exclusion: { in: %w[deletion] })
  validates(:reason, presence: true, length: { maximum: 100 }, uniqueness: { case_sensitive: false })
  validates(:text, length: { maximum: 1_000 })
  validates(:order, uniqueness: true, numericality: { only_numeric: true })
  validate(:validate_name_unchanged, on: :update)

  before_validation(on: :create) do
    self.order = (PostFlagReason.maximum(:order) || 0) + 1 if order.blank?
  end

  modactions(:post_flag_reason)
    .add(:create, :creator, on: :create) { { name: name, reason: reason } }
    .add(:update, :updater, on: :update) { { name: name, reason: reason, old_reason: reason_before_last_save } }
    .add(:delete, :destroyer, on: :destroy) { { name: name, reason: reason, user_id: creator_id } }

  def self.log_reorder(changes, user)
    ModAction.log!(user, :post_flag_reasons_reorder, nil, total: changes)
  end

  def self.available_includes
    %i[creator]
  end

  # flags and api clients refer to reasons by name
  def validate_name_unchanged
    errors.add(:name, "cannot be changed") if name_changed?
  end

  # some reasons are tied to code by name
  def usable_on?(post, user)
    case name
    when "uploading_guidelines" then post.flaggable_for_guidelines?(user)
    when "stuck_in_progress" then post.flaggable_for_stuck_in_progress?(user)
    when "dnp_artist" then Feature.enabled?(:avoid_posting)
    else true
    end
  end

  def flag_reason(parent_id = nil)
    reason.gsub("%PARENT_ID%", parent_id.to_s)
  end
end
