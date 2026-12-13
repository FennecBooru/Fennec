# frozen_string_literal: true

class AutomodRule < ApplicationRecord
  belongs_to_user(:creator, ip: true, clones: :updater)
  belongs_to_user(:updater, ip: true)
  resolvable(:destroyer)
  validates(:name, presence: true, length: { maximum: 100 }, uniqueness: { case_sensitive: false })
  validates(:description, length: { maximum: 1_000 })
  validates(:regex, presence: true, length: { maximum: 1_000 })
  validate(:validate_regex)
  validate(:validate_targets)
  normalizes(:targets, with: ->(targets) { targets.compact_blank.uniq })

  scope(:enabled, -> { where(enabled: true) })

  modactions(:automod_rule)
    .add(:create, :creator, on: :create) { { name: name, regex: regex } }
    .add(:update, :updater, on: :update) { { name: name, old_name: name_before_last_save, regex: regex, old_regex: regex_before_last_save, enabled: enabled, old_enabled: enabled_before_last_save } }
    .add(:delete, :destroyer, on: :destroy) { { name: name, regex: regex } }

  module SearchMethods
    def query_dsl
      super
        .field(:name)
        .field(:regex)
        .field(:enabled)
        .association(:creator)
    end
  end

  extend(SearchMethods)

  def self.available_includes
    %i[creator]
  end

  def self.check_later(record, targets, user)
    return unless Feature.enabled?(:automod)
    return if targets.empty? || user.nil? || user.is_system?
    return unless enabled.exists?
    AutomodCheckJob.perform_later(record, targets.map(&:to_s))
  end

  # opens a ticket for the first rule that matches any of the targets
  def self.check!(record, targets)
    # it may have been turned off since the job was queued
    return unless Feature.enabled?(:automod)
    return if Ticket.active.exists?(model: record)
    rules = enabled.order(:id).to_a
    rule = targets.lazy.filter_map do |target|
      text = AutomodTarget.text_for(record, target)
      next if text.blank?
      rules.find { |r| r.targets.include?(target.to_s) && r.match?(text) }
    end.first
    return if rule.nil?

    Ticket.create!(model: record, creator: User.system, creator_ip_addr: "127.0.0.1", reason: rule.ticket_reason)
  end

  def match?(text)
    compile(1.0).match?(text)
  rescue RegexpError
    false
  end

  def ticket_reason
    "AutoMod: #{name}\n#{description}".strip.truncate(AdminConfig.instance.ticket_max_size)
  end

  private

  def compile(timeout)
    Regexp.new(regex, Regexp::IGNORECASE, timeout: timeout)
  end

  # ones that are already there can be from a plugin that was removed
  def validate_targets
    invalid = targets - targets_was - AutomodTarget.names
    errors.add(:targets, "are invalid: #{invalid.join(', ')}") if invalid.any?
  end

  def validate_regex
    return if regex.blank?
    # a quick check for catastrophic backtracking
    compile(0.5).match?("#{'a' * 100}\u0000")
  rescue Regexp::TimeoutError
    errors.add(:regex, "takes too long to match")
  rescue RegexpError => e
    errors.add(:regex, "is invalid: #{e.message}")
  end
end
