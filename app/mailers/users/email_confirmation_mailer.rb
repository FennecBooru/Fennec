# frozen_string_literal: true

module Users
  class EmailConfirmationMailer < ApplicationMailer
    helper(ApplicationHelper)
    helper(UsersHelper)
    include(UsersHelper)

    default(from: Fennec.config.email.from_addr, content_type: "text/html")

    def confirmation(user)
      return if user.email_verification_key.blank?
      @user = user
      headers["List-Unsubscribe"] = "<#{Routes.users_email_notification_url(user_id: @user.id, sig: email_sig(@user, :unsubscribe), host: Fennec.config.hostname, only_path: false)}>"
      mail(to: @user.email, subject: "#{AdminConfig.instance.app_name} account confirmation")
    end
  end
end
