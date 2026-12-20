# frozen_string_literal: true

require("test_helper")

class PrivateMessageOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of private messages") do
    should("match what's returned") do
      message = create(:private_message)

      assert_matches_openapi(PrivateMessage, private_message_path(message, format: :json), as: message.to, optional: %w[is_deleted is_deleted_by_sender is_deleted_by_recipient])
      get_auth(private_message_path(message, format: :json), message.to)

      assert(response.parsed_body.key?("is_deleted"))
      assert_not(response.parsed_body.key?("is_deleted_by_sender"))
    end
  end
end
