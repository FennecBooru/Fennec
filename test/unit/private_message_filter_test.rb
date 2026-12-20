# frozen_string_literal: true

require("test_helper")

class PrivateMessageFilterTest < ActiveSupport::TestCase
  def create_private_message(body, title)
    PrivateMessage.create!(to: @receiver, from: @sender, body: body, title: title)
  end

  context("A private message filter") do
    setup do
      @receiver = create(:user)
      @sender = create(:user)
    end

    context("for a word") do
      setup do
        @private_message_filter = @receiver.create_private_message_filter(words: "banned")
      end

      should("filter on that word in the body") do
        create_private_message("banned", "okay")

        assert_predicate(@receiver.received_private_messages.last, :is_read?)
      end

      should("filter on that word in the title") do
        create_private_message("okay", "banned")

        assert_predicate(@receiver.received_private_messages.last, :is_read?)
      end

      should("be case insensitive") do
        create_private_message("Banned.", "okay")

        assert_predicate(@receiver.received_private_messages.last, :is_read?)
      end
    end

    context("for a user name") do
      setup do
        @private_message_filter = @receiver.create_private_message_filter(words: @sender.name)
      end

      should("filter on the sender") do
        create_private_message("okay", "okay")

        assert_predicate(@receiver.received_private_messages.last, :is_read?)
      end
    end

    context("containing multiple words") do
      should("filter private messages containing any of the words") do
        @receiver.create_private_message_filter(words: "foo bar spam")
        create_private_message("this is a test (not *SPAM*)", "hello world")

        assert_predicate(@receiver.received_private_messages.last, :is_read?)
      end
    end
  end
end
