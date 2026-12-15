# frozen_string_literal: true

require("test_helper")

class StaffNotesControllerTest < ActionDispatch::IntegrationTest
  context("The staff notes controller") do
    setup do
      @mod = create(:moderator_user)
      @user = create(:user)
    end

    context("index action") do
      should("search by creator and updater") do
        other = create(:janitor_user)
        note = StaffNote.create!(user: @user, creator: @mod, creator_ip_addr: "127.0.0.1", body: "first")
        StaffNote.create!(user: @user, creator: other, creator_ip_addr: "127.0.0.1", body: "second")
        [{ creator_id: @mod.id }, { creator_name: @mod.name }, { updater_id: @mod.id }, { updater_name: @mod.name }].each do |search|
          get_auth(staff_notes_path(format: :json), @mod, params: { search: search })

          assert_equal([note.id], response.parsed_body.pluck("id"), search.inspect)
        end
      end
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
