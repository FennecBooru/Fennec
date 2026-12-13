# frozen_string_literal: true

require("test_helper")

module Posts
  class FlagReasonsControllerTest < ActionDispatch::IntegrationTest
    context("The post flag reasons controller") do
      setup do
        @admin = create(:admin_user)
        @reason = create(:post_flag_reason)
      end

      context("index action") do
        should("render") do
          get_auth(post_flag_reasons_path, @admin)

          assert_response(:success)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::ANONYMOUS).get(post_flag_reasons_path)
          end
        end
      end

      context("new action") do
        context("access control") do
          asserts do
            access.gte(User::Levels::ADMIN).get(new_post_flag_reason_path)
          end
        end
      end

      context("edit action") do
        should("render") do
          get_auth(edit_post_flag_reason_path(@reason), @admin)

          assert_response(:success)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::ADMIN).get { edit_post_flag_reason_path(@reason) }
          end
        end
      end

      context("create action") do
        should("work") do
          assert_difference(%w[PostFlagReason.count ModAction.count], 1) do
            post_auth(post_flag_reasons_path, @admin, params: { post_flag_reason: { name: "new_reason", reason: "New reason", text: "abc", require_explanation: true } })
          end

          reason = PostFlagReason.last

          assert_equal("new_reason", reason.name)
          assert_predicate(reason, :require_explanation)
          assert_equal(PostFlagReason.maximum(:order), reason.order)
        end

        should("not allow reserved names") do
          assert_no_difference("PostFlagReason.count") do
            post_auth(post_flag_reasons_path, @admin, params: { post_flag_reason: { name: "deletion", reason: "New reason" } })
          end
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::ADMIN).post(post_flag_reasons_path).params { { post_flag_reason: { name: "reason_#{SecureRandom.hex(4)}", reason: SecureRandom.hex(8) } } }.success(:redirect)
          end
        end
      end

      context("update action") do
        should("work") do
          put_auth(post_flag_reason_path(@reason), @admin, params: { post_flag_reason: { reason: "xxx", require_parent: true } })

          @reason.reload

          assert_equal("xxx", @reason.reason)
          assert_predicate(@reason, :require_parent)
        end

        should("not change the name") do
          put_auth(post_flag_reason_path(@reason), @admin, params: { post_flag_reason: { name: "xxx" } })

          assert_not_equal("xxx", @reason.reload.name)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::ADMIN).put { post_flag_reason_path(@reason) }.params { { post_flag_reason: { reason: SecureRandom.hex(8) } } }.success(:redirect)
          end
        end
      end

      context("destroy action") do
        should("work") do
          assert_difference("PostFlagReason.count", -1) do
            delete_auth(post_flag_reason_path(@reason), @admin)
          end
        end
      end

      context("reorder action") do
        setup do
          @order = PostFlagReason.order(:order).pluck(:id).reverse.each_with_index.map { |id, index| { id: id, order: index + 1 } }
        end

        should("set every reason's order") do
          assert_difference(-> { ModAction.where(action: "post_flag_reasons_reorder").count } => 1) do
            post_auth(reorder_post_flag_reasons_path(format: :json), @admin, params: @order.to_json, headers: { "CONTENT_TYPE" => "application/json" })
          end

          assert_response(:no_content)
          assert_equal(@order.pluck(:id), PostFlagReason.order(:order).pluck(:id))
        end

        should("require every reason") do
          post_auth(reorder_post_flag_reasons_path(format: :json), @admin, params: @order.drop(1).to_json, headers: { "CONTENT_TYPE" => "application/json" })

          assert_response(:bad_request)
        end

        should("not be allowed for moderators") do
          post_auth(reorder_post_flag_reasons_path(format: :json), create(:moderator_user), params: @order.to_json, headers: { "CONTENT_TYPE" => "application/json" })

          assert_response(:forbidden)
        end
      end
    end
  end
end
