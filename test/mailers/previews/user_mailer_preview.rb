# frozen_string_literal: true

class UserMailerPreview < ActionMailer::Preview
  def private_message_notice
    private_message = User.admins.first.received_private_messages.first
    UserMailer.private_message_notice(private_message)
  end

  def forum_notice
    topic = ForumTopic.first
    posts = topic.posts
    user = topic.creator

    UserMailer.forum_notice(user, topic, posts)
  end
end
