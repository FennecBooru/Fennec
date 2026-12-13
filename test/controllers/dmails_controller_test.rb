# frozen_string_literal: true

require("test_helper")

class DmailsControllerTest < ActionDispatch::IntegrationTest
  context("The dmails controller") do
    setup do
      @user = create(:user)
      @user2 = create(:user)
      @mod = create(:moderator_user)
      @dmail = create(:dmail, to: @user, from: @user2)
    end

    context("new action") do
      should("render") do
        get_auth(new_dmail_path, @user)

        assert_response(:success)
      end

      context("with a respond_to_id") do
        should("check privileges") do
          get_auth(new_dmail_path, @user2, params: { respond_to_id: @dmail.id })

          assert_response(:forbidden)
        end

        should("prefill the fields") do
          get_auth(new_dmail_path, @user, params: { respond_to_id: @dmail.id })

          assert_response(:success)
        end

        context("and a forward flag") do
          should("not populate the to field") do
            get_auth(new_dmail_path, @user, params: { respond_to_id: @dmail.id, forward: true })

            assert_response(:success)
          end
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).get(new_dmail_path)
        end
      end
    end

    context("index action") do
      should("show dmails owned by the current user by sent") do
        get_auth(dmails_path, @user, params: { folder: "sent" })

        assert_response(:success)
      end

      should("show dmails owned by the current user by received") do
        get_auth(dmails_path, @user, params: { older: "received" })

        assert_response(:success)
      end

      should("work for json") do
        get_auth(dmails_path, @user, params: { format: :json })

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).get(dmails_path)
          access.gte(User::Levels::REJECTED).json.get(dmails_path)
        end
      end

      context("search parameters") do
        subject { dmails_path }
        setup do
          Dmail.delete_all
          @to = create(:user)
          @from = create(:user)
          @dmail = create(:dmail, to: @to, from: @from, from_ip_addr: "127.0.0.2", title: "foo", body: "bar", is_read: true, is_spam: false)
          @owner = create(:owner_user)
        end

        asserts do
          search(:title_matches, "foo").records { [@dmail] }.user { @to }
          search(:message_matches, "bar").records { [@dmail] }.user { @to }
          search(:is_read, "true").records { [@dmail] }.user { @to }
          search(:is_spam, "false").records { [@dmail] }.user { @owner }
          search(:ip_addr, "127.0.0.2").records { [@dmail] }.user { @owner }
          search(:read, "true").records { [@dmail] }.user { @to }
          search(:to_id).value { @to.id }.records { [@dmail] }.user { @to }
          search(:to_name).value { @to.name }.records { [@dmail] }.user { @to }
          search(:from_id).value { @from.id }.records { [@dmail] }.user { @to }
          search(:from_name).value { @from.name }.records { [@dmail] }.user { @to }
          search.shared.records { [@dmail] }.user { @to }
        end
      end
    end

    context("show action") do
      should("show dmails to the recipient") do
        get_auth(dmail_path(@dmail), @dmail.to)

        assert_response(:success)
        assert_predicate(@dmail.reload, :is_read?)
        assert_predicate(@dmail.to.notifications.last, :is_read?)
      end

      should("also show dmails to the sender, without marking it read") do
        get_auth(dmail_path(@dmail), @dmail.from)

        assert_response(:success)
        assert_not_predicate(@dmail.reload, :is_read?)
      end

      should("not mark the dmail as read for json requests") do
        get_auth(dmail_path(@dmail), @dmail.to, params: { format: :json })

        assert_response(:success)
        assert_not_predicate(@dmail.reload, :is_read?)
        assert_not_predicate(@dmail.to.notifications.last, :is_read?)
      end

      should("not mark the dmail as read when shown to users that don't own it") do
        get_auth(dmail_path(@dmail, key: @dmail.key), @mod)

        assert_response(:success)
        assert_not_predicate(@dmail.reload, :is_read?)
        assert_not_predicate(@dmail.to.notifications.last, :is_read?)
      end

      should("not show dmails to an unrelated user") do
        get_auth(dmail_path(@dmail), create(:user))

        assert_response(:forbidden)
      end

      should("show dmails with a key for moderators") do
        get_auth(dmail_path(@dmail, key: @dmail.key), @mod)

        assert_response(:success)
      end

      should("not show dmails with a key for non-moderators who aren't a party to it") do
        get_auth(dmail_path(@dmail, key: @dmail.key), create(:user))

        assert_response(:forbidden)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).get { |user| dmail_path(create(:dmail, to: user, from: create(:user))) }
          access.gte(User::Levels::REJECTED).json.get { |user| dmail_path(create(:dmail, to: user, from: create(:user))) }
        end
      end
    end

    context("mark as read action") do
      should("mark the dmail as read") do
        put_auth(mark_as_read_dmail_path(@dmail), @dmail.to, params: { format: :json })

        assert_response(:success)
        assert_predicate(@dmail.reload, :is_read?)
        assert_predicate(@dmail.to.notifications.last, :is_read?)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).put { |user| mark_as_read_dmail_path(create(:dmail, to: user, from: create(:user))) }
          access.gte(User::Levels::REJECTED).json.put { |user| mark_as_read_dmail_path(create(:dmail, to: user, from: create(:user))) }
        end
      end
    end

    context("mark as unread action") do
      should("mark the dmail as unread") do
        @dmail.mark_as_read!(@dmail.to)

        assert_equal(0, @dmail.to.reload.unread_dmail_count)
        assert_not_predicate(@dmail.to, :has_mail?)
        assert_equal(0, @dmail.to.reload.unread_notification_count)
        assert_not_predicate(@dmail.to, :has_unread_notifications?)

        put_auth(mark_as_unread_dmail_path(@dmail), @dmail.to, params: { format: :json })

        assert_response(:success)
        assert_not_predicate(@dmail.reload, :is_read?)
        assert_not_predicate(@dmail.to.notifications.last, :is_read?)

        assert_equal(1, @dmail.to.reload.unread_dmail_count)
        assert_predicate(@dmail.to, :has_mail?)
        assert_equal(1, @dmail.to.reload.unread_notification_count)
        assert_predicate(@dmail.to, :has_unread_notifications?)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).put { |user| mark_as_unread_dmail_path(create(:dmail, to: user, from: create(:user))) }.success(:redirect)
          access.gte(User::Levels::REJECTED).json.put { |user| mark_as_unread_dmail_path(create(:dmail, to: user, from: create(:user))) }
        end
      end
    end

    context("create action") do
      setup do
        @user2 = create(:user)
      end

      should("create a single message shared by the sender and recipient") do
        assert_difference("Dmail.count", 1) do
          dmail_attribs = { to_id: @user2.id, title: "abc", body: "abc" }
          post_auth(dmails_path, @user, params: { dmail: dmail_attribs })

          assert_redirected_to(dmail_path(Dmail.last))
        end
      end

      should("link a reply to the message it responded to, end to end through the reply form") do
        get_auth(new_dmail_path, @user, params: { respond_to_id: @dmail.id })

        assert_response(:success)

        assert_difference("Dmail.count", 1) do
          post_auth(dmails_path, @user, params: { dmail: { to_id: @dmail.from_id, title: "Re: #{@dmail.title}", body: "reply", parent_id: @dmail.id } })
        end

        reply = Dmail.find_by(from_id: @user.id, body: "reply")

        assert_equal(@dmail.id, reply.parent_id)
      end

      should("allow api keys for users with dmail api access") do
        @user.update!(allow_dmail_api: true)

        assert_difference("Dmail.count", 1) do
          method_api_key_authenticated(:post, dmails_path, @user, params: { dmail: { to_id: @user2.id, title: "abc", body: "abc" }, format: :json })
        end

        assert_response(:success)
      end

      should("consume an idempotency token") do
        token = create(:idempotency_token, resource_type: "Dmail", user: @user)
        assert_difference("Dmail.count", 1) do
          post_auth(dmails_path, @user, params: { dmail: { to_id: @user2.id, title: "abc", body: "abc" }, idempotency_token: token.token })
        end

        assert_not_nil(token.reload.consumed_at)
      end

      should("not consume an idempotency token for an invalid request") do
        token = create(:idempotency_token, resource_type: "Dmail", user: @user)
        assert_no_difference("Dmail.count") do
          post_auth(dmails_path, @user, params: { dmail: { to_id: @user2.id, title: "", body: "abc" }, idempotency_token: token.token })
        end

        assert_nil(token.reload.consumed_at)
      end

      should("not create with a consumed idempotency token") do
        token = create(:idempotency_token, resource_type: "Dmail", user: @user, consumed_at: Time.current)
        assert_no_difference("Dmail.count") do
          post_auth(dmails_path, @user, params: { dmail: { to_id: @user2.id, title: "abc", body: "abc" }, idempotency_token: token.token, format: :json })

          assert_response(:unprocessable_content)
        end
      end

      context("access control") do
        setup { @admin = create(:admin_user) }
        asserts do
          access.gte(User::Levels::REJECTED).post(dmails_path).params { { dmail: { to_id: @admin.id, title: "abc", body: "abc" } } }.success(:redirect)
          access.none.api_key.post(dmails_path).params { { dmail: { to_id: @admin.id, title: "abc", body: "abc" } } }
        end
      end
    end

    context("destroy action") do
      should("allow deletion by the recipient, without affecting the sender's side") do
        delete_auth(dmail_path(@dmail), @user)

        assert_redirected_to(dmails_path)
        @dmail.reload

        assert_predicate(@dmail, :is_deleted_by_recipient?)
        assert_not(@dmail.is_deleted_by_sender?)
      end

      should("allow deletion by the sender, without affecting the recipient's side") do
        delete_auth(dmail_path(@dmail), @user2)

        assert_redirected_to(dmails_path)
        @dmail.reload

        assert_predicate(@dmail, :is_deleted_by_sender?)
        assert_not(@dmail.is_deleted_by_recipient?)
      end

      should("not allow deletion by an unrelated user") do
        delete_auth(dmail_path(@dmail), create(:user))
        @dmail.reload

        assert_not(@dmail.is_deleted_by_sender?)
        assert_not(@dmail.is_deleted_by_recipient?)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).delete { |user| dmail_path(create(:dmail, to: user, from: create(:user))) }.success(:redirect)
          access.gte(User::Levels::REJECTED).json.delete { |user| dmail_path(create(:dmail, to: user, from: create(:user))) }.success(:no_content)
        end
      end
    end

    context("spam") do
      setup do
        @mod_dmail = create(:dmail, from: @user, to: @mod)
        SpamDetector.stubs(:enabled?).returns(true)
        stub_request(:post, %r{https://.*\.rest\.akismet\.com/(\d\.?)+/comment-check}).to_return(status: 200, body: "true")
        stub_request(:post, %r{https://.*\.rest\.akismet\.com/(\d\.?)+/submit-spam}).to_return(status: 200, body: nil)
        stub_request(:post, %r{https://.*\.rest\.akismet\.com/(\d\.?)+/submit-ham}).to_return(status: 200, body: nil)
      end

      should("mark spam dmails as spam") do
        SpamDetector.any_instance.stubs(:spam?).returns(true)
        assert_difference({ "User.system.tickets.count" => 1, "Dmail.count" => 1 }) do
          post_auth(dmails_path, @user, params: { dmail: { to_id: @user2.id, title: "abc", body: "abc" } })

          assert_redirected_to(dmail_path(@user.sent_dmails.last))
        end
        @ticket = User.system.tickets.last
        @dmail = @user2.received_dmails.last

        assert_equal(@dmail, @ticket.model)
        assert_equal("Spam.", @ticket.reason)
        assert_predicate(@dmail, :is_spam?)
        assert_predicate(@dmail, :is_deleted_by_recipient?)
      end

      should("not mark moderator dmails as spam") do
        # no need to stub anything, it should return false due to Trusted+ bypassing spam checks
        assert_difference({ "User.system.tickets.count" => 0, "Dmail.count" => 1 }) do
          post_auth(dmails_path, @mod, params: { dmail: { to_id: @user.id, title: "abc", body: "abc" } })

          assert_redirected_to(dmail_path(@mod.sent_dmails.last))
        end
        @dmail = @user.received_dmails.last

        assert_not(@dmail.is_spam?)
        assert_not(@dmail.is_deleted_by_recipient?)
      end

      should("auto ban spammers") do
        SpamDetector.any_instance.stubs(:spam?).returns(true)
        Ticket.delete_all

        stub_const(SpamDetector, :AUTOBAN_THRESHOLD, 1) do
          assert_difference({ "Ban.count" => 1, "User.system.tickets.count" => 1, "Dmail.count" => 1 }) do
            post_auth(dmails_path, @user, params: { dmail: { to_id: @user2.id, title: "abc", body: "abc" } })

            assert_redirected_to(dmail_path(@user.sent_dmails.last))
          end
        end
        @ticket = User.system.tickets.last
        @dmail = @user2.received_dmails.last

        assert_equal(@dmail, @ticket.model)
        assert_equal("Spam.", @ticket.reason)
        assert_equal("Automatically Banned", @ticket.ticket_messages.last.body)
        assert_equal("approved", @ticket.status)
        assert_predicate(@dmail, :is_spam?)
        assert_predicate(@dmail, :is_deleted_by_recipient?)
        assert_predicate(@user.reload, :is_banned?)
      end

      context("mark spam action") do
        should("work and report false negative") do
          SpamDetector.any_instance.expects(:spam!).times(1)

          assert_not(@mod_dmail.reload.is_spam?)
          put_auth(mark_spam_dmail_path(@mod_dmail), @mod)

          assert_redirected_to(dmail_path(@mod_dmail))
          assert_predicate(@mod_dmail.reload, :is_spam?)
        end

        should("work but not report false negative if ticket exists") do
          SpamDetector.any_instance.expects(:spam!).never
          User.system.tickets.create!(model: @mod_dmail, reason: "Spam.", creator_ip_addr: "127.0.0.1")

          assert_not(@mod_dmail.reload.is_spam?)
          put_auth(mark_spam_dmail_path(@mod_dmail), @mod)

          assert_redirected_to(dmail_path(@mod_dmail))
          assert_predicate(@mod_dmail.reload, :is_spam?)
        end

        context("access control") do
          setup { SpamDetector.any_instance.stubs(:spam!).returns(true) }
          asserts do
            access.gte(User::Levels::MODERATOR).put { |user| mark_spam_dmail_path(create(:dmail, to: user, from: create(:user))) }.success(:redirect)
            access.gte(User::Levels::MODERATOR).json.put { |user| mark_spam_dmail_path(create(:dmail, to: user, from: create(:user))) }
          end
        end
      end

      context("mark not spam action") do
        should("work and not report false positive") do
          SpamDetector.any_instance.expects(:ham!).never
          @mod_dmail.update_column(:is_spam, true)

          assert_predicate(@mod_dmail.reload, :is_spam?)
          put_auth(mark_not_spam_dmail_path(@mod_dmail), @mod)

          assert_redirected_to(dmail_path(@mod_dmail))
          assert_not(@mod_dmail.reload.is_spam?)
        end

        should("work and report false positive if ticket exists") do
          SpamDetector.any_instance.expects(:ham!).times(1)
          User.system.tickets.create!(model: @mod_dmail, reason: "Spam.", creator_ip_addr: "127.0.0.1")
          @mod_dmail.update_column(:is_spam, true)

          assert_predicate(@mod_dmail.reload, :is_spam?)
          put_auth(mark_not_spam_dmail_path(@mod_dmail), @mod)

          assert_redirected_to(dmail_path(@mod_dmail))
          assert_not(@mod_dmail.reload.is_spam?)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::MODERATOR).put { |user| mark_not_spam_dmail_path(create(:dmail, to: user, from: create(:user))) }.success(:redirect)
            access.gte(User::Levels::MODERATOR).json.put { |user| mark_not_spam_dmail_path(create(:dmail, to: user, from: create(:user))) }
          end
        end
      end
    end

    context("when messages between members are disabled") do
      setup do
        stub_admin_config(:enable_user_dmails, false)
      end

      should("keep existing messages readable without a respond link") do
        get_auth(dmails_path, @user)

        assert_response(:success)
        get_auth(dmail_path(@dmail), @user)

        assert_response(:success)
        assert_select("a", text: "Respond", count: 0)
      end

      should("not send messages to other members") do
        assert_no_difference("Dmail.count") do
          post_auth(dmails_path, @user, params: { dmail: { to_id: @user2.id, title: "abc", body: "abc" } })
        end
        assert_difference("Dmail.count", 1) do
          post_auth(dmails_path, @user, params: { dmail: { to_id: @mod.id, title: "abc", body: "abc" } })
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
