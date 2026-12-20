# frozen_string_literal: true

require("test_helper")

# rubocop:disable-next YiffSpace/CurrentOutsideOfRequests -- simulating the viewer for private_message_reference_source
class PrivateMessagesHelperTest < ActionView::TestCase
  include(PrivateMessagesHelper)

  context("private_message_reference_source") do
    setup do
      @user = create(:user)
      @private_message = create(:private_message, to: @user)
    end

    should("be blank when there's no reference data") do
      CurrentUser.scoped(@user) do
        assert_nil(private_message_reference_source(@private_message))
      end
    end

    should("link to the ticket when the viewer can see it") do
      ticket = create(:ticket, creator: @user, model: create(:comment))
      @private_message.update_column(:reference_data, { "type" => "ticket", "ticket_id" => ticket.id })

      CurrentUser.scoped(@user) do
        assert_includes(private_message_reference_source(@private_message), "Ticket ##{ticket.id}")
        assert_includes(private_message_reference_source(@private_message), "href")
      end
    end

    should("fall back to plain text when the viewer can't see the ticket") do
      other_creator = create(:user)
      ticket = create(:ticket, creator: other_creator, model: create(:comment, creator: other_creator))
      @private_message.update_column(:reference_data, { "type" => "ticket", "ticket_id" => ticket.id })

      CurrentUser.scoped(@user) do
        assert_equal("Ticket ##{ticket.id}", private_message_reference_source(@private_message))
      end
    end

    should("fall back to plain text when the ticket no longer exists") do
      @private_message.update_column(:reference_data, { "type" => "ticket", "ticket_id" => 0 })

      CurrentUser.scoped(@user) do
        assert_equal("Ticket #0", private_message_reference_source(@private_message))
      end
    end

    should("titleize unknown source types") do
      @private_message.update_column(:reference_data, { "type" => "post_approval" })

      CurrentUser.scoped(@user) do
        assert_equal("Post Approval", private_message_reference_source(@private_message))
      end
    end
  end
end
