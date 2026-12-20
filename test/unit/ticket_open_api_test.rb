# frozen_string_literal: true

require("test_helper")

class TicketOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of tickets") do
    should("match what's returned") do
      ticket = create(:ticket, model: create(:user))
      create(:ticket_message, ticket: ticket)

      assert_matches_openapi(Ticket, tickets_path(format: :json), as: ticket.creator, optional: %w[creator_id])
      assert_matches_openapi(TicketMessage, ticket_messages_path(ticket, format: :json), as: ticket.creator)
    end
  end
end
