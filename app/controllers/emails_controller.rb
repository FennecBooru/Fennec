# frozen_string_literal: true

class EmailsController < ApplicationController
  respond_to(:html)
  requires_email

  def resend_confirmation
    if IpBan.is_banned?(CurrentUser.ip_addr)
      redirect_to(home_users_path, notice: "An error occurred trying to send an activation email")
      return
    end

    raise(User::PrivilegeError, "Must be logged in to resend verification email.") if CurrentUser.user.is_anonymous?
    raise(User::PrivilegeError, "Account already active.") if CurrentUser.user.is_verified?
    raise(User::PrivilegeError, "Cannot send confirmation because the email is not allowed.") if EmailBlacklist.is_banned?(CurrentUser.user.email)
    if RateLimiter.throttle!("emailconfirm:#{CurrentUser.user.id}", limit: 1, period: 10.minutes)
      raise(User::PrivilegeError, "Confirmation email sent too recently. Please wait at least 10 minutes between sends.")
    end

    CurrentUser.user.send_email_confirmation
    redirect_to(home_users_path, notice: "Activation email resent")
  end

  def activate_user
    if IpBan.is_banned?(CurrentUser.ip_addr)
      redirect_to(home_users_path, notice: "An error occurred trying to activate your account")
      return
    end

    user, key = verify_get_user(:activate)
    raise(User::PrivilegeError, "Account cannot be activated because the email is not allowed.") if EmailBlacklist.is_banned?(user.email)
    raise(User::PrivilegeError, "Account already activated.") if user.is_verified?
    raise(User::PrivilegeError, "Invalid activation link.") unless user.email_verification_key_matches?(key)

    user.mark_verified!(CurrentUser.user)
    UserEvent.create_from_request!(user, :email_verify, request)

    redirect_to(home_users_path, notice: "Account activated")
  end

  private

  # Links carry [user_id, email_verification_key]; older id-only links are rejected
  def verify_get_user(purpose)
    message = EmailLinkValidator.validate(params[:sig], purpose)
    raise(User::PrivilegeError, "Invalid activation link.") unless message.is_a?(Array) && message.size == 2
    user = User.find_by(id: message[0])
    raise(User::PrivilegeError, "Invalid activation link.") if user.nil?
    [user, message[1]]
  end
end
