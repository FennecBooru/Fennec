# frozen_string_literal: true

require("test_helper")

module Users
  class PrivateMessageFiltersControllerTest < ActionDispatch::IntegrationTest
    context("The private message filters controller") do
      setup do
        @user1 = create(:user)
        @user2 = create(:user)
      end

      context("edit action") do
        should("render for a message") do
          admin = create(:admin_user)
          [@user1, admin].each do |user|
            get_auth(edit_users_private_message_filter_path(private_message_id: create(:private_message, to: user, from: @user2).id), user)

            assert_response(:success)
          end
        end
      end

      context("update action") do
        setup do
          @private_message = create(:private_message, from: @user1)
        end

        should("work") do
          put_auth(users_private_message_filter_path, @user1, params: { private_message_filter: { words: "owned" } })

          assert_equal("owned", @user1.reload.private_message_filter.try(&:words))
        end

        should("not allow a user to create a filter belonging to another user") do
          params = {
            private_message_id:     @private_message.id,
            private_message_filter: {
              words:   "owned",
              user_id: @user2.id,
            },
          }

          put_auth(users_private_message_filter_path, @user1, params: params)

          assert_not_equal("owned", @user2.reload.private_message_filter.try(&:words))
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::REJECTED).put(users_private_message_filter_path).params({ private_message_filter: { words: "owned" } }).success(:redirect)
            access.gte(User::Levels::REJECTED).json.put(users_private_message_filter_path).params({ private_message_filter: { words: "owned" } })
          end
        end
      end
    end
  end
end
