# frozen_string_literal: true

require("test_helper")

module Posts
  class DeletionReasonsControllerTest < ActionDispatch::IntegrationTest
    context("The post deletion reasons controller") do
      setup do
        @admin = create(:admin_user)
        create_list(:post_deletion_reason, 2)
        @order = PostDeletionReason.order(:order).pluck(:id).reverse.each_with_index.map { |id, index| { id: id, order: index + 1 } }
      end

      context("reorder action") do
        should("swap orders") do
          assert_difference(-> { ModAction.where(action: "post_deletion_reasons_reorder").count } => 1) do
            post_auth(reorder_post_deletion_reasons_path(format: :json), @admin, params: @order.to_json, headers: { "CONTENT_TYPE" => "application/json" })
          end

          assert_response(:no_content)
          assert_equal(@order.pluck(:id), PostDeletionReason.order(:order).pluck(:id))
        end

        should("keep spacing") do
          order = [{ id: nil, order: 1 }] + @order.map { |row| row.merge(order: row[:order] + 1) }
          post_auth(reorder_post_deletion_reasons_path(format: :json), @admin, params: order.to_json, headers: { "CONTENT_TYPE" => "application/json" })

          assert_response(:no_content)
          assert_equal((2..order.size).to_a, PostDeletionReason.order(:order).pluck(:order))
        end

        should("not allow duplicate orders") do
          order = @order.map { |row| row.merge(order: 1) }
          post_auth(reorder_post_deletion_reasons_path(format: :json), @admin, params: order.to_json, headers: { "CONTENT_TYPE" => "application/json" })

          assert_response(:bad_request)
        end

        should("require every reason") do
          post_auth(reorder_post_deletion_reasons_path(format: :json), @admin, params: @order.drop(1).to_json, headers: { "CONTENT_TYPE" => "application/json" })

          assert_response(:bad_request)
        end

        should("not be allowed for moderators") do
          post_auth(reorder_post_deletion_reasons_path(format: :json), create(:moderator_user), params: @order.to_json, headers: { "CONTENT_TYPE" => "application/json" })

          assert_response(:forbidden)
        end
      end
    end
  end
end
