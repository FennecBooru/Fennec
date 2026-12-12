# frozen_string_literal: true

module Users
  class PasswordResetsController < ApplicationController
    include(RecoveryRequestGuard)

    requires_email

    def new
      @nonce = UserPasswordResetNonce.new_with_current(:user)
    end

    def edit
      @nonce = UserPasswordResetNonce.find_by(user_id: params[:uid], key: params[:key])
    end

    def create
      email = params[:email].to_s.strip
      case throttle_recovery_request(email, new_users_password_reset_path, "password_reset")
      when :rejected
        return
      when :allowed
        ::User.with_email(email).each do |user|
          next if user.is_moderator?
          UserEvent.create_from_request!(user, :password_reset, request)
          UserPasswordResetNonce.create(user_id: user.id)
        end
      end
      redirect_to(new_users_password_reset_path, notice: RecoveryRequestGuard::GENERIC_NOTICE)
    end

    def update
      @nonce = UserPasswordResetNonce.find_by(user_id: params[:uid], key: params[:key])
      return redirect_to(new_users_password_reset_path, notice: "Invalid reset token") if @nonce.nil?
      return redirect_to(new_users_password_reset_path, notice: "Reset expired") if @nonce.expired?

      if @nonce.reset_user!(params[:password], params[:password_confirm])
        redirect_to(new_users_password_reset_path, notice: "Password reset")
      else
        render(:edit, status: :unprocessable_content)
      end
    end
  end
end
