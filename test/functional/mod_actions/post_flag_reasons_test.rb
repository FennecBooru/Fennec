# frozen_string_literal: true

require("test_helper")
require_relative("helper")

module ModActions
  class PostFlagReasonsTest < ActiveSupport::TestCase
    include(Helper)
    include(Rails.application.routes.url_helpers)

    context("mod actions for post flag reasons") do
      setup do
        @reason = create(:post_flag_reason, creator: @admin)
        set_count!
      end

      should("format post_flag_reason_create correctly") do
        @reason = create(:post_flag_reason, creator: @admin)

        assert_matches(
          actions: %w[post_flag_reason_create],
          text:    "Created post flag reason \"#{@reason.reason}\" (#{@reason.name})",
          subject: @reason,
          name:    @reason.name,
          reason:  @reason.reason,
        )
      end

      should("format post_flag_reason_delete correctly") do
        @reason.destroy_with(@admin)

        assert_matches(
          actions: %w[post_flag_reason_delete],
          text:    "Deleted post flag reason \"#{@reason.reason}\" (#{@reason.name}) by #{user(@admin)}",
          subject: @reason,
          name:    @reason.name,
          reason:  @reason.reason,
          user_id: @admin.id,
        )
      end

      should("format post_flag_reasons_reorder correctly") do
        PostFlagReason.log_reorder(2, @admin)

        assert_matches(
          actions: %w[post_flag_reasons_reorder],
          text:    "Changed the order of 2 post flag reasons.",
          subject: nil,
          total:   2,
        )
      end

      context("post_flag_reason_update") do
        setup do
          @original = @reason.dup
        end

        should("format no changes correctly") do
          @reason.save

          assert_matches(
            actions:    %w[post_flag_reason_update],
            text:       "Updated post flag reason \"#{@reason.reason}\" (#{@reason.name})",
            subject:    @reason,
            name:       @reason.name,
            reason:     @reason.reason,
            old_reason: @original.reason,
          )
        end

        should("format reason changes correctly") do
          @reason.update_with!(@admin, reason: "xxx")

          assert_matches(
            actions:    %w[post_flag_reason_update],
            text:       <<~TEXT.strip,
              Updated post flag reason "#{@reason.reason}" (#{@reason.name})
              Changed reason from "#{@original.reason}" to "#{@reason.reason}"
            TEXT
            subject:    @reason,
            name:       @reason.name,
            reason:     @reason.reason,
            old_reason: @original.reason,
          )
        end
      end
    end
  end
end
