# frozen_string_literal: true

require("test_helper")

class StaffNotesControllerTest < ActionDispatch::IntegrationTest
  context("The staff notes controller") do
    setup do
      @mod = create(:moderator_user)
      @user = create(:user)
    end

    context("create action") do
      should("consume an idempotency token") do
        token = create(:idempotency_token, resource_type: "StaffNote", user: @mod)
        assert_difference("StaffNote.count", 1) do
          post_auth(user_staff_notes_path(@user), @mod, params: { staff_note: { body: "xxx" }, idempotency_token: token.token })
        end

        assert_not_nil(token.reload.consumed_at)
      end

      should("not consume an idempotency token for an invalid request") do
        token = create(:idempotency_token, resource_type: "StaffNote", user: @mod)
        assert_no_difference("StaffNote.count") do
          post_auth(user_staff_notes_path(@user), @mod, params: { staff_note: { body: "x" * 10_001 }, idempotency_token: token.token })
        end

        assert_nil(token.reload.consumed_at)
      end

      should("not create with a consumed idempotency token") do
        token = create(:idempotency_token, resource_type: "StaffNote", user: @mod, consumed_at: Time.current)
        assert_no_difference("StaffNote.count") do
          post_auth(user_staff_notes_path(@user), @mod, params: { staff_note: { body: "xxx" }, idempotency_token: token.token, format: :json })

          assert_response(:unprocessable_content)
        end
      end
    end
  end
end
