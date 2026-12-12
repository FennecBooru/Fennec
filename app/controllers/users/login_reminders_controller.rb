# frozen_string_literal: true

module Users
  class LoginRemindersController < ApplicationController
    include(RecoveryRequestGuard)

    requires_email

    def new
    end

    def create
      email = params.dig(:user, :email).to_s.strip
      case throttle_recovery_request(email, new_users_login_reminder_path, "login_reminder")
      when :rejected
        return
      when :allowed
        user = User.with_email(email).first
        LoginReminderMailer.notice(user).deliver_now if user
      end
      redirect_to(new_users_login_reminder_path, notice: RecoveryRequestGuard::GENERIC_NOTICE)
    end
  end
end
