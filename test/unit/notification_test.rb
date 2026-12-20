# frozen_string_literal: true

require("test_helper")

class NotificationTest < ActiveSupport::TestCase
  context("A notification") do
    setup do
      @user = create(:user)
    end

    should("increment user's unread_notification_count") do
      assert_not(@user.reload.has_unread_notifications?)
      assert_difference("@user.reload.unread_notification_count", 1) do
        create(:notification, user: @user)
      end
      assert_predicate(@user.reload, :has_unread_notifications?)
    end

    should("decrement user's unread_notification_count") do
      notification = create(:notification, user: @user)

      assert_predicate(@user.reload, :has_unread_notifications?)
      assert_difference("@user.reload.unread_notification_count", -1) do
        notification.update_with!(@user, is_read: true)
      end
      assert_not(@user.reload.has_unread_notifications?)
    end

    should("link the post for replacement notifications") do
      @user.update_columns(created_at: 2.weeks.ago)
      replacement = create(:png_replacement, creator: @user, post: create(:post))
      @user.update!(upload_notifications: %w[replacement_approve])
      @user.notify_for_upload(replacement, :replacement_approve)

      assert_equal("Your replacement on post ##{replacement.post_id} was approved", @user.notifications.last.message)
    end

    should("also mark the private message as read for private message notifications") do
      private_message = create(:private_message, to: @user)
      notification = create(:notification, user: @user, category: "private_message", data: { private_message_id: private_message.id })

      assert_not(private_message.reload.is_read)
      notification.mark_as_read!(@user)

      assert(private_message.reload.is_read)
    end
  end
end
