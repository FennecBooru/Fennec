# frozen_string_literal: true

class UserPasswordResetNonce < ApplicationRecord
  has_secure_token(:key)
  after_create(:deliver_notice)
  belongs_to_user(:user)

  def self.prune!
    where(created_at: ...2.days.ago).destroy_all
  end

  def deliver_notice
    if Fennec.config.enable_email? && user.email.present?
      Users::PasswordResetMailer.reset_request(user, self).deliver_now
    end
  end

  # only the password validations need to pass, so accounts that are otherwise invalid can still recover
  def reset_user!(pass, confirm)
    pass = "" unless pass.is_a?(String)
    confirm = "" unless confirm.is_a?(String)
    user.password = pass
    user.password_confirmation = confirm
    user.validate
    # the length validation is skipped for a blank password on existing users
    user.errors.add(:password, :blank) if pass.blank?

    password_errors = user.errors.where(:password) + user.errors.where(:password_confirmation)
    if password_errors.any?
      password_errors.each { |error| errors.add(:base, error.full_message) }
      return false
    end

    # also removes this nonce
    user.upgrade_password(pass)
    true
  end

  def expired?
    created_at < 24.hours.ago
  end
end
