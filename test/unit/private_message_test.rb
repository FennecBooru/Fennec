# frozen_string_literal: true

require("test_helper")

class PrivateMessageTest < ActiveSupport::TestCase
  context("A private message") do
    setup do
      @user = create(:user)
      @mod = create(:moderator_user)
      ActionMailer::Base.delivery_method = :test
      ActionMailer::Base.perform_deliveries = true
      ActionMailer::Base.deliveries = []
    end

    context("filter") do
      setup do
        @recipient = create(:user)
        @recipient.create_private_message_filter(words: "banned")
        @private_message = build(:private_message, title: "xxx", body: "banned word here", to: @recipient, from: @user)
      end

      should("detect banned words") do
        assert(@recipient.private_message_filter.filtered?(@private_message))
      end

      should("autoread if it has a banned word") do
        @private_message.save

        assert_predicate(@private_message, :is_read?)
      end

      should("not update the recipient's has_mail if filtered") do
        @private_message.save
        @recipient.reload

        assert_not(@recipient.has_mail?)
      end

      should("be ignored when sender is a moderator") do
        @private_message = create(:private_message, body: "banned word here", to: @recipient, from: @mod)

        assert_not(@recipient.private_message_filter.filtered?(@private_message))
        assert_not(@private_message.is_read?)
        assert_predicate(@recipient, :has_mail?)
      end

      context("that is empty") do
        setup do
          @recipient.private_message_filter.update(words: "   ")
        end

        should("not filter everything") do
          assert_not(@recipient.private_message_filter.filtered?(@private_message))
        end
      end
    end

    context("search") do
      should("return results based on title contents") do
        private_message = create(:private_message, title: "xxx", body: "bbb", from: @user)

        matches = PrivateMessage.search({ title_matches: "x*" }, @user)

        assert_equal([private_message.id], matches.map(&:id))

        matches = PrivateMessage.search({ title_matches: "X*" }, @user)

        assert_equal([private_message.id], matches.map(&:id))

        matches = PrivateMessage.search({ message_matches: "aaa" }, @user)

        assert_empty(matches)
      end

      should("return results based on body contents") do
        create(:private_message, body: "xxx", from: @user)
        matches = PrivateMessage.search({ message_matches: "xxx" }, @user)

        assert_predicate(matches, :any?)
        matches = PrivateMessage.search({ message_matches: "aaa" }, @user)

        assert_empty(matches)
      end
    end

    should("create only one row per send") do
      @new_user = create(:user)
      assert_difference("PrivateMessage.count", 1) do
        PrivateMessage.create!(to_id: @new_user.id, title: "foo", body: "foo", from: @user)
      end
    end

    should("default reference_data to an empty hash") do
      private_message = create(:private_message, from: @user)

      assert_equal({}, private_message.reference_data)
    end

    should("store arbitrary reference_data") do
      private_message = create(:private_message, from: @user, reference_data: { type: "ticket", ticket_id: 5 })

      assert_equal({ "type" => "ticket", "ticket_id" => 5 }, private_message.reload.reference_data)
    end

    should("should parse user names") do
      private_message = build(:private_message, from: @user)
      private_message.to_id = nil
      private_message.to_name = @user.name

      assert_equal(private_message.to_id, @user.id)
    end

    should("construct a response") do
      private_message = create(:private_message, from: @user)
      response = private_message.build_response

      assert_equal("Re: #{private_message.title}", response.title)
      assert_equal(private_message.from_id, response.to_id)
      assert_equal(private_message.to_id, response.from_id)
      assert_equal(private_message.id, response.parent_id)
    end

    context("threading") do
      setup do
        @a_owner = create(:user)
        @b_owner = create(:user)
      end

      should("resolve parent/replies/thread_ancestors across a whole chain") do
        # a_owner -> b_owner, then alternating replies: b_owner -> a_owner -> b_owner -> a_owner
        a = PrivateMessage.create!(title: "a", body: "a", to: @b_owner, from: @a_owner)

        b_draft = a.build_response
        b = PrivateMessage.create!(title: b_draft.title, body: "b", to_id: b_draft.to_id, from: @b_owner, parent_id: b_draft.parent_id)

        c_draft = b.build_response
        c = PrivateMessage.create!(title: c_draft.title, body: "c", to_id: c_draft.to_id, from: @a_owner, parent_id: c_draft.parent_id)

        d_draft = c.build_response
        d = PrivateMessage.create!(title: d_draft.title, body: "d", to_id: d_draft.to_id, from: @b_owner, parent_id: d_draft.parent_id)

        assert_equal(%w[a b c], d.thread_ancestors.map(&:body))
        assert_equal(c.id, d.parent_id)
        assert_equal([d.id], c.replies.map(&:id))
        assert_equal([b.id], a.replies.map(&:id))
      end

      should("reject a parent the sender never received") do
        unrelated = create(:private_message, to: @a_owner, from: create(:user))
        private_message = build(:private_message, from: @b_owner, parent_id: unrelated.id)

        assert_not(private_message.valid?)
        assert_includes(private_message.errors[:parent], "must be a message you received")
      end
    end

    should("record the from user's ip addr") do
      private_message = create(:private_message, from: @user)

      assert_equal(@user.ip_addr, private_message.from_ip_addr.to_s)
    end

    should("send an email if the user wants it") do
      user = create(:user, receive_email_notifications: true)
      assert_difference("ActionMailer::Base.deliveries.size", 1) do
        create(:private_message, to: user)
      end
    end

    should("not send an email if no_email_notification is set") do
      user = create(:user, receive_email_notifications: true)
      assert_no_difference("ActionMailer::Base.deliveries.size") do
        create(:private_message, to: user, no_email_notification: true)
        PrivateMessage.create_automated(to: user, title: "test", body: "abc", no_email_notification: true)
      end
      assert_equal(2, PrivateMessage.count)
    end

    should("be marked as read after the user reads it") do
      private_message = create(:private_message, to: @user)

      assert_not(private_message.is_read?)
      private_message.mark_as_read!(@user)

      assert_predicate(private_message, :is_read?)
    end

    should("notify the recipient he has mail") do
      recipient = create(:user)
      private_message = PrivateMessage.create!(title: "hello", body: "hello", to: recipient, from: @user)
      recipient.reload

      assert_predicate(recipient, :has_mail?)
      assert_equal(1, recipient.unread_private_message_count)

      private_message.mark_as_read!(recipient)

      recipient.reload

      assert_not(recipient.has_mail?)
      assert_equal(0, recipient.unread_private_message_count)
    end

    should("be visible to both the sender and the recipient") do
      recipient = create(:user)
      private_message = create(:private_message, from: @user, to: recipient)

      assert(private_message.visible_to?(@user))
      assert(private_message.visible_to?(recipient))
      assert_not(private_message.visible_to?(create(:user)))
    end

    should("allow either party to delete their own side without affecting the other") do
      recipient = create(:user)
      private_message = create(:private_message, from: @user, to: recipient)

      private_message.soft_delete_for!(recipient)

      assert_predicate(private_message.reload, :is_deleted_by_recipient?)
      assert_not(private_message.is_deleted_by_sender?)
      assert_not(PrivateMessage.not_deleted_for(recipient).exists?(private_message.id))
      assert(PrivateMessage.not_deleted_for(@user).exists?(private_message.id))

      private_message.soft_delete_for!(@user)

      assert_predicate(private_message.reload, :is_deleted_by_sender?)
    end

    context("that is automated") do
      setup do
        @bot = create(:user)
        User.stubs(:system).returns(@bot)
      end

      should("only create a copy for the recipient") do
        PrivateMessage.create_automated(to: @user, title: "test", body: "test")

        assert(@user.received_private_messages.exists?(from: @bot, title: "test", body: "test"))
      end

      should("fail gracefully if recipient doesn't exist") do
        assert_nothing_raised do
          private_message = PrivateMessage.create_automated(to_name: "this_name_does_not_exist", title: "test", body: "test")

          assert_equal(["must exist"], private_message.errors[:to])
        end
      end
    end

    context("marking as read") do
      setup do
        @recipient = create(:user)
      end

      should("update the recipient's unread private message count") do
        private_message = create(:private_message, to: @recipient, from: @user)

        assert_equal(1, @recipient.reload.unread_private_message_count)
        private_message.mark_as_read!(@recipient)

        assert_equal(0, @recipient.reload.unread_private_message_count)
      end

      should("mark all related notifications as read") do
        private_message = create(:private_message, to: @recipient, from: @user)

        assert_equal(1, @recipient.notifications.unread.count)
        private_message.mark_as_read!(@recipient)

        assert_equal(0, @recipient.notifications.unread.count)
      end
    end

    context("marking as unread") do
      setup do
        @recipient = create(:user)
      end

      should("update the recipient's unread private message count") do
        private_message = create(:private_message, to: @recipient, from: @user)
        private_message.mark_as_read!(@recipient)

        assert_equal(0, @recipient.reload.unread_private_message_count)
        private_message.mark_as_unread!(@recipient)

        assert_equal(1, @recipient.reload.unread_private_message_count)
      end

      should("mark all related notifications as unread") do
        private_message = create(:private_message, to: @recipient, from: @user)
        private_message.mark_as_read!(@recipient)

        assert_equal(0, @recipient.notifications.unread.count)
        private_message.mark_as_unread!(@recipient)

        assert_equal(1, @recipient.notifications.unread.count)
      end
    end

    context("when messages between members are disabled") do
      setup do
        @recipient = create(:user)
        @existing = create(:private_message, to: @recipient, from: @user)
        stub_admin_config(:enable_user_private_messages, false)
      end

      should("not allow members to message each other") do
        private_message = build(:private_message, to: @recipient, from: @user)
        reply = build(:private_message, to: @user, from: @recipient, parent: @existing)

        assert_not(private_message.valid?)
        assert_includes(private_message.errors[:to_name], "is not a valid recipient. You may only message staff")
        assert_not(reply.valid?)
      end

      should("still allow messages with staff and automated messages") do
        assert_predicate(build(:private_message, to: @mod, from: @user), :valid?)
        assert_predicate(build(:private_message, to: @user, from: @mod), :valid?)
        assert_predicate(build(:private_message, to: @user, from: User.system), :valid?)
        assert_predicate(build(:private_message, to: @recipient, from: @user, bypass_limits: true), :valid?)
      end
    end

    context("during validation") do
      subject { build(:private_message) }

      should_not(allow_value(" ").for(:title))
      should_not(allow_value(" ").for(:body))
      should_not(allow_value(nil).for(:to))
    end
  end
end
