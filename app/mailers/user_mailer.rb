# frozen_string_literal: true

class UserMailer < ApplicationMailer
  helper(ApplicationHelper)
  helper(UsersHelper)
  include(UsersHelper)

  default(from: Fennec.config.email.from_addr, content_type: "text/html")

  def private_message_notice(private_message)
    @private_message = private_message
    headers["List-Unsubscribe"] = "<#{Routes.users_email_notification_url(user_id: @private_message.from.id, sig: email_sig(@private_message.from, :unsubscribe), host: Fennec.config.hostname, only_path: false)}>"
    mail(to: "#{private_message.to.name} <#{private_message.to.email}>", subject: "#{AdminConfig.instance.app_name} - Message received from #{private_message.from.name}")
  end

  def forum_notice(user, forum_topic, forum_posts)
    @user = user
    @forum_topic = forum_topic
    @forum_posts = forum_posts
    headers["List-Unsubscribe"] = "<#{Routes.users_email_notification_url(user_id: @user.id, sig: email_sig(@user, :unsubscribe), host: Fennec.config.hostname, only_path: false)}>"
    mail(to: "#{user.name} <#{user.email}>", subject: "#{AdminConfig.instance.app_name} forum topic #{forum_topic.title} updated")
  end
end
