# frozen_string_literal: true

require("test_helper")

module Posts
  module Replacements
    class RejectionReasonsControllerTest < ActionDispatch::IntegrationTest
      context("The post replacement rejection reasons controller") do
        setup do
          @admin = create(:admin_user)
          create_list(:post_replacement_rejection_reason, 2)
          @order = PostReplacementRejectionReason.order(:order).pluck(:id).reverse.each_with_index.map { |id, index| { id: id, order: index + 1 } }
        end

        context("reorder action") do
          should("swap orders") do
            assert_difference(-> { ModAction.where(action: "post_replacement_rejection_reasons_reorder").count } => 1) do
              post_auth(reorder_post_replacement_rejection_reasons_path(format: :json), @admin, params: @order.to_json, headers: { "CONTENT_TYPE" => "application/json" })
            end

            assert_response(:no_content)
            assert_equal(@order.pluck(:id), PostReplacementRejectionReason.order(:order).pluck(:id))
          end

          should("keep spacing") do
            order = [{ id: nil, order: 1 }] + @order.map { |row| row.merge(order: row[:order] + 1) }
            post_auth(reorder_post_replacement_rejection_reasons_path(format: :json), @admin, params: order.to_json, headers: { "CONTENT_TYPE" => "application/json" })

            assert_response(:no_content)
            assert_equal((2..order.size).to_a, PostReplacementRejectionReason.order(:order).pluck(:order))
          end

          should("not allow duplicate orders") do
            order = @order.map { |row| row.merge(order: 1) }
            post_auth(reorder_post_replacement_rejection_reasons_path(format: :json), @admin, params: order.to_json, headers: { "CONTENT_TYPE" => "application/json" })

            assert_response(:bad_request)
          end

          should("require every reason") do
            post_auth(reorder_post_replacement_rejection_reasons_path(format: :json), @admin, params: @order.drop(1).to_json, headers: { "CONTENT_TYPE" => "application/json" })

            assert_response(:bad_request)
          end

          should("not be allowed for moderators") do
            post_auth(reorder_post_replacement_rejection_reasons_path(format: :json), create(:moderator_user), params: @order.to_json, headers: { "CONTENT_TYPE" => "application/json" })

            assert_response(:forbidden)
          end
        end
      end
    end
  end
end
