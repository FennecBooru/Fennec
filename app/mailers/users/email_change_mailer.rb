# frozen_string_literal: true

module Users
  class EmailChangeMailer < ApplicationMailer
    default(from: Fennec.config.email.from_addr, content_type: "text/html")

    def notice(user, old_email)
      @user = user
      mail(to: old_email, subject: "#{AdminConfig.instance.app_name} email changed")
    end
  end
end
