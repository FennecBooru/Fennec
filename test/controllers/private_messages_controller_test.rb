# frozen_string_literal: true

require("test_helper")

class PrivateMessagesControllerTest < ActionDispatch::IntegrationTest
  context("The private messages controller") do
    setup do
      @user = create(:user)
      @user2 = create(:user)
      @mod = create(:moderator_user)
      @private_message = create(:private_message, to: @user, from: @user2)
    end

    context("new action") do
      should("render") do
        get_auth(new_private_message_path, @user)

        assert_response(:success)
      end

      context("with a respond_to_id") do
        should("check privileges") do
          get_auth(new_private_message_path, @user2, params: { respond_to_id: @private_message.id })

          assert_response(:forbidden)
        end

        should("prefill the fields") do
          get_auth(new_private_message_path, @user, params: { respond_to_id: @private_message.id })

          assert_response(:success)
        end

        context("and a forward flag") do
          should("not populate the to field") do
            get_auth(new_private_message_path, @user, params: { respond_to_id: @private_message.id, forward: true })

            assert_response(:success)
          end
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).get(new_private_message_path)
        end
      end
    end

    context("index action") do
      should("show private messages owned by the current user by sent") do
        get_auth(private_messages_path, @user, params: { folder: "sent" })

        assert_response(:success)
      end

      should("show private messages owned by the current user by received") do
        get_auth(private_messages_path, @user, params: { older: "received" })

        assert_response(:success)
      end

      should("work for json") do
        get_auth(private_messages_path, @user, params: { format: :json })

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).get(private_messages_path)
          access.gte(User::Levels::REJECTED).json.get(private_messages_path)
        end
      end

      context("search parameters") do
        subject { private_messages_path }
        setup do
          PrivateMessage.delete_all
          @to = create(:user)
          @from = create(:user)
          @private_message = create(:private_message, to: @to, from: @from, from_ip_addr: "127.0.0.2", title: "foo", body: "bar", is_read: true, is_spam: false)
          @owner = create(:owner_user)
        end

        asserts do
          search(:title_matches, "foo").records { [@private_message] }.user { @to }
          search(:message_matches, "bar").records { [@private_message] }.user { @to }
          search(:is_read, "true").records { [@private_message] }.user { @to }
          search(:is_spam, "false").records { [@private_message] }.user { @owner }
          search(:ip_addr, "127.0.0.2").records { [@private_message] }.user { @owner }
          search(:read, "true").records { [@private_message] }.user { @to }
          search(:to_id).value { @to.id }.records { [@private_message] }.user { @to }
          search(:to_name).value { @to.name }.records { [@private_message] }.user { @to }
          search(:from_id).value { @from.id }.records { [@private_message] }.user { @to }
          search(:from_name).value { @from.name }.records { [@private_message] }.user { @to }
          search.shared.records { [@private_message] }.user { @to }
        end
      end
    end

    context("show action") do
      should("show private messages to the recipient") do
        get_auth(private_message_path(@private_message), @private_message.to)

        assert_response(:success)
        assert_predicate(@private_message.reload, :is_read?)
        assert_predicate(@private_message.to.notifications.last, :is_read?)
      end

      should("also show private messages to the sender, without marking it read") do
        get_auth(private_message_path(@private_message), @private_message.from)

        assert_response(:success)
        assert_not_predicate(@private_message.reload, :is_read?)
      end

      should("not mark the private message as read for json requests") do
        get_auth(private_message_path(@private_message), @private_message.to, params: { format: :json })

        assert_response(:success)
        assert_not_predicate(@private_message.reload, :is_read?)
        assert_not_predicate(@private_message.to.notifications.last, :is_read?)
      end

      should("not mark the private message as read when shown to users that don't own it") do
        get_auth(private_message_path(@private_message, key: @private_message.key), @mod)

        assert_response(:success)
        assert_not_predicate(@private_message.reload, :is_read?)
        assert_not_predicate(@private_message.to.notifications.last, :is_read?)
      end

      should("not show private messages to an unrelated user") do
        get_auth(private_message_path(@private_message), create(:user))

        assert_response(:forbidden)
      end

      should("show private messages with a key for moderators") do
        get_auth(private_message_path(@private_message, key: @private_message.key), @mod)

        assert_response(:success)
      end

      should("not show private messages with a key for non-moderators who aren't a party to it") do
        get_auth(private_message_path(@private_message, key: @private_message.key), create(:user))

        assert_response(:forbidden)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).get { |user| private_message_path(create(:private_message, to: user, from: create(:user))) }
          access.gte(User::Levels::REJECTED).json.get { |user| private_message_path(create(:private_message, to: user, from: create(:user))) }
        end
      end
    end

    context("mark as read action") do
      should("mark the private message as read") do
        put_auth(mark_as_read_private_message_path(@private_message), @private_message.to, params: { format: :json })

        assert_response(:success)
        assert_predicate(@private_message.reload, :is_read?)
        assert_predicate(@private_message.to.notifications.last, :is_read?)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).put { |user| mark_as_read_private_message_path(create(:private_message, to: user, from: create(:user))) }
          access.gte(User::Levels::REJECTED).json.put { |user| mark_as_read_private_message_path(create(:private_message, to: user, from: create(:user))) }
        end
      end
    end

    context("mark as unread action") do
      should("mark the private message as unread") do
        @private_message.mark_as_read!(@private_message.to)

        assert_equal(0, @private_message.to.reload.unread_private_message_count)
        assert_not_predicate(@private_message.to, :has_mail?)
        assert_equal(0, @private_message.to.reload.unread_notification_count)
        assert_not_predicate(@private_message.to, :has_unread_notifications?)

        put_auth(mark_as_unread_private_message_path(@private_message), @private_message.to, params: { format: :json })

        assert_response(:success)
        assert_not_predicate(@private_message.reload, :is_read?)
        assert_not_predicate(@private_message.to.notifications.last, :is_read?)

        assert_equal(1, @private_message.to.reload.unread_private_message_count)
        assert_predicate(@private_message.to, :has_mail?)
        assert_equal(1, @private_message.to.reload.unread_notification_count)
        assert_predicate(@private_message.to, :has_unread_notifications?)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).put { |user| mark_as_unread_private_message_path(create(:private_message, to: user, from: create(:user))) }.success(:redirect)
          access.gte(User::Levels::REJECTED).json.put { |user| mark_as_unread_private_message_path(create(:private_message, to: user, from: create(:user))) }
        end
      end
    end

    context("create action") do
      setup do
        @user2 = create(:user)
      end

      should("create a single message shared by the sender and recipient") do
        assert_difference("PrivateMessage.count", 1) do
          private_message_attribs = { to_id: @user2.id, title: "abc", body: "abc" }
          post_auth(private_messages_path, @user, params: { private_message: private_message_attribs })

          assert_redirected_to(private_message_path(PrivateMessage.last))
        end
      end

      should("link a reply to the message it responded to, end to end through the reply form") do
        get_auth(new_private_message_path, @user, params: { respond_to_id: @private_message.id })

        assert_response(:success)

        assert_difference("PrivateMessage.count", 1) do
          post_auth(private_messages_path, @user, params: { private_message: { to_id: @private_message.from_id, title: "Re: #{@private_message.title}", body: "reply", parent_id: @private_message.id } })
        end

        reply = PrivateMessage.find_by(from_id: @user.id, body: "reply")

        assert_equal(@private_message.id, reply.parent_id)
      end

      should("allow api keys for users with private message api access") do
        @user.update!(allow_private_message_api: true)

        assert_difference("PrivateMessage.count", 1) do
          method_api_key_authenticated(:post, private_messages_path, @user, params: { private_message: { to_id: @user2.id, title: "abc", body: "abc" }, format: :json })
        end

        assert_response(:success)
      end

      should("consume an idempotency token") do
        token = create(:idempotency_token, resource_type: "PrivateMessage", user: @user)
        assert_difference("PrivateMessage.count", 1) do
          post_auth(private_messages_path, @user, params: { private_message: { to_id: @user2.id, title: "abc", body: "abc" }, idempotency_token: token.token })
        end

        assert_not_nil(token.reload.consumed_at)
      end

      should("not consume an idempotency token for an invalid request") do
        token = create(:idempotency_token, resource_type: "PrivateMessage", user: @user)
        assert_no_difference("PrivateMessage.count") do
          post_auth(private_messages_path, @user, params: { private_message: { to_id: @user2.id, title: "", body: "abc" }, idempotency_token: token.token })
        end

        assert_nil(token.reload.consumed_at)
      end

      should("not create with a consumed idempotency token") do
        token = create(:idempotency_token, resource_type: "PrivateMessage", user: @user, consumed_at: Time.current)
        assert_no_difference("PrivateMessage.count") do
          post_auth(private_messages_path, @user, params: { private_message: { to_id: @user2.id, title: "abc", body: "abc" }, idempotency_token: token.token, format: :json })

          assert_response(:unprocessable_content)
        end
      end

      context("access control") do
        setup { @admin = create(:admin_user) }
        asserts do
          access.gte(User::Levels::REJECTED).post(private_messages_path).params { { private_message: { to_id: @admin.id, title: "abc", body: "abc" } } }.success(:redirect)
          access.none.api_key.post(private_messages_path).params { { private_message: { to_id: @admin.id, title: "abc", body: "abc" } } }
        end
      end
    end

    context("destroy action") do
      should("allow deletion by the recipient, without affecting the sender's side") do
        delete_auth(private_message_path(@private_message), @user)

        assert_redirected_to(private_messages_path)
        @private_message.reload

        assert_predicate(@private_message, :is_deleted_by_recipient?)
        assert_not(@private_message.is_deleted_by_sender?)
      end

      should("allow deletion by the sender, without affecting the recipient's side") do
        delete_auth(private_message_path(@private_message), @user2)

        assert_redirected_to(private_messages_path)
        @private_message.reload

        assert_predicate(@private_message, :is_deleted_by_sender?)
        assert_not(@private_message.is_deleted_by_recipient?)
      end

      should("not allow deletion by an unrelated user") do
        delete_auth(private_message_path(@private_message), create(:user))
        @private_message.reload

        assert_not(@private_message.is_deleted_by_sender?)
        assert_not(@private_message.is_deleted_by_recipient?)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).delete { |user| private_message_path(create(:private_message, to: user, from: create(:user))) }.success(:redirect)
          access.gte(User::Levels::REJECTED).json.delete { |user| private_message_path(create(:private_message, to: user, from: create(:user))) }.success(:no_content)
        end
      end
    end

    context("spam") do
      setup do
        @mod_private_message = create(:private_message, from: @user, to: @mod)
        SpamDetector.stubs(:enabled?).returns(true)
        stub_request(:post, %r{https://.*\.rest\.akismet\.com/(\d\.?)+/comment-check}).to_return(status: 200, body: "true")
        stub_request(:post, %r{https://.*\.rest\.akismet\.com/(\d\.?)+/submit-spam}).to_return(status: 200, body: nil)
        stub_request(:post, %r{https://.*\.rest\.akismet\.com/(\d\.?)+/submit-ham}).to_return(status: 200, body: nil)
      end

      should("mark spam private messages as spam") do
        SpamDetector.any_instance.stubs(:spam?).returns(true)
        assert_difference({ "User.system.tickets.count" => 1, "PrivateMessage.count" => 1 }) do
          post_auth(private_messages_path, @user, params: { private_message: { to_id: @user2.id, title: "abc", body: "abc" } })

          assert_redirected_to(private_message_path(@user.sent_private_messages.last))
        end
        @ticket = User.system.tickets.last
        @private_message = @user2.received_private_messages.last

        assert_equal(@private_message, @ticket.model)
        assert_equal("Spam.", @ticket.reason)
        assert_predicate(@private_message, :is_spam?)
        assert_predicate(@private_message, :is_deleted_by_recipient?)
      end

      should("not mark moderator private messages as spam") do
        # no need to stub anything, it should return false due to Trusted+ bypassing spam checks
        assert_difference({ "User.system.tickets.count" => 0, "PrivateMessage.count" => 1 }) do
          post_auth(private_messages_path, @mod, params: { private_message: { to_id: @user.id, title: "abc", body: "abc" } })

          assert_redirected_to(private_message_path(@mod.sent_private_messages.last))
        end
        @private_message = @user.received_private_messages.last

        assert_not(@private_message.is_spam?)
        assert_not(@private_message.is_deleted_by_recipient?)
      end

      should("auto ban spammers") do
        SpamDetector.any_instance.stubs(:spam?).returns(true)
        Ticket.delete_all

        stub_const(SpamDetector, :AUTOBAN_THRESHOLD, 1) do
          assert_difference({ "Ban.count" => 1, "User.system.tickets.count" => 1, "PrivateMessage.count" => 1 }) do
            post_auth(private_messages_path, @user, params: { private_message: { to_id: @user2.id, title: "abc", body: "abc" } })

            assert_redirected_to(private_message_path(@user.sent_private_messages.last))
          end
        end
        @ticket = User.system.tickets.last
        @private_message = @user2.received_private_messages.last

        assert_equal(@private_message, @ticket.model)
        assert_equal("Spam.", @ticket.reason)
        assert_equal("Automatically Banned", @ticket.ticket_messages.last.body)
        assert_equal("approved", @ticket.status)
        assert_predicate(@private_message, :is_spam?)
        assert_predicate(@private_message, :is_deleted_by_recipient?)
        assert_predicate(@user.reload, :is_banned?)
      end

      context("mark spam action") do
        should("work and report false negative") do
          SpamDetector.any_instance.expects(:spam!).times(1)

          assert_not(@mod_private_message.reload.is_spam?)
          put_auth(mark_spam_private_message_path(@mod_private_message), @mod)

          assert_redirected_to(private_message_path(@mod_private_message))
          assert_predicate(@mod_private_message.reload, :is_spam?)
        end

        should("work but not report false negative if ticket exists") do
          SpamDetector.any_instance.expects(:spam!).never
          User.system.tickets.create!(model: @mod_private_message, reason: "Spam.", creator_ip_addr: "127.0.0.1")

          assert_not(@mod_private_message.reload.is_spam?)
          put_auth(mark_spam_private_message_path(@mod_private_message), @mod)

          assert_redirected_to(private_message_path(@mod_private_message))
          assert_predicate(@mod_private_message.reload, :is_spam?)
        end

        context("access control") do
          setup { SpamDetector.any_instance.stubs(:spam!).returns(true) }
          asserts do
            access.gte(User::Levels::MODERATOR).put { |user| mark_spam_private_message_path(create(:private_message, to: user, from: create(:user))) }.success(:redirect)
            access.gte(User::Levels::MODERATOR).json.put { |user| mark_spam_private_message_path(create(:private_message, to: user, from: create(:user))) }
          end
        end
      end

      context("mark not spam action") do
        should("work and not report false positive") do
          SpamDetector.any_instance.expects(:ham!).never
          @mod_private_message.update_column(:is_spam, true)

          assert_predicate(@mod_private_message.reload, :is_spam?)
          put_auth(mark_not_spam_private_message_path(@mod_private_message), @mod)

          assert_redirected_to(private_message_path(@mod_private_message))
          assert_not(@mod_private_message.reload.is_spam?)
        end

        should("work and report false positive if ticket exists") do
          SpamDetector.any_instance.expects(:ham!).times(1)
          User.system.tickets.create!(model: @mod_private_message, reason: "Spam.", creator_ip_addr: "127.0.0.1")
          @mod_private_message.update_column(:is_spam, true)

          assert_predicate(@mod_private_message.reload, :is_spam?)
          put_auth(mark_not_spam_private_message_path(@mod_private_message), @mod)

          assert_redirected_to(private_message_path(@mod_private_message))
          assert_not(@mod_private_message.reload.is_spam?)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::MODERATOR).put { |user| mark_not_spam_private_message_path(create(:private_message, to: user, from: create(:user))) }.success(:redirect)
            access.gte(User::Levels::MODERATOR).json.put { |user| mark_not_spam_private_message_path(create(:private_message, to: user, from: create(:user))) }
          end
        end
      end
    end

    context("the old urls") do
      should("redirect to the new ones") do
        get("/dmails")

        assert_redirected_to("/messages")
        get("/dmails/#{@private_message.id}.json?key=abc")

        assert_redirected_to("/messages/#{@private_message.id}.json?key=abc")
        get("/users/dmail_filter/edit?private_message_id=1")

        assert_redirected_to("/users/message_filter/edit?private_message_id=1")
      end
    end

    context("with a different name") do
      should("use it") do
        stub_admin_config(:private_message_name, "Letter")
        stub_admin_config(:private_message_plural_name, "Letters")
        get_auth(settings_users_path, @user, params: { tab: "messages" })

        assert_select("settings-group[name='private_messages']", "Letters")
        assert_select("settings-entry settings-head", "Disable Letters")
        assert_equal("Create Letter", Permissions.name("private_messages", "create"))
        assert_equal("Letter Filter", Permissions.controller("users/private_message_filters"))
        assert_equal("Daily Letter Limit", AdminConfig::Fields.all_fields.find { |field| field.attribute == :private_message_day_limit }.name)
      end
    end

    context("when messages between members are disabled") do
      setup do
        stub_admin_config(:enable_user_private_messages, false)
      end

      should("keep existing messages readable without a respond link") do
        get_auth(private_messages_path, @user)

        assert_response(:success)
        get_auth(private_message_path(@private_message), @user)

        assert_response(:success)
        assert_select("a", text: "Respond", count: 0)
      end

      should("not send messages to other members") do
        assert_no_difference("PrivateMessage.count") do
          post_auth(private_messages_path, @user, params: { private_message: { to_id: @user2.id, title: "abc", body: "abc" } })
        end
        assert_difference("PrivateMessage.count", 1) do
          post_auth(private_messages_path, @user, params: { private_message: { to_id: @mod.id, title: "abc", body: "abc" } })
        end
      end

      should("only link to messaging staff on profiles") do
        get_auth(user_path(@user2), @user)

        assert_select("a", text: "Send message", count: 0)
        get_auth(user_path(@mod), @user)

        assert_select("a", text: "Send message")
      end
    end
  end
end
