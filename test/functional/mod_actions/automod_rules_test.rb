# frozen_string_literal: true

require("test_helper")
require_relative("helper")

module ModActions
  class AutomodRulesTest < ActiveSupport::TestCase
    include(Helper)
    include(Rails.application.routes.url_helpers)

    context("mod actions for automod rules") do
      setup do
        @rule = create(:automod_rule, creator: @admin)
        set_count!
      end

      context("automod_rule_create") do
        setup do
          @rule = create(:automod_rule, creator: @admin)
        end

        should("format correctly for users") do
          CurrentUser.scoped(@user) do # rubocop:disable YiffSpace/CurrentOutsideOfRequests
            assert_matches(
              actions: %w[automod_rule_create],
              text:    "Created automod rule \"#{@rule.name}\"",
              subject: @rule,
              name:    @rule.name,
            )
          end
        end

        should("format correctly for admins") do
          CurrentUser.scoped(@admin) do # rubocop:disable YiffSpace/CurrentOutsideOfRequests
            assert_matches(
              actions: %w[automod_rule_create],
              text:    "Created automod rule \"#{@rule.name}\": [nodtext]#{@rule.regex}[/nodtext]",
              subject: @rule,
              name:    @rule.name,
              regex:   @rule.regex,
            )
          end
        end
      end

      should("format automod_rule_delete correctly") do
        @rule.destroy_with(@admin)

        CurrentUser.scoped(@admin) do # rubocop:disable YiffSpace/CurrentOutsideOfRequests
          assert_matches(
            actions: %w[automod_rule_delete],
            text:    "Deleted automod rule \"#{@rule.name}\": [nodtext]#{@rule.regex}[/nodtext]",
            subject: @rule,
            name:    @rule.name,
            regex:   @rule.regex,
          )
        end
      end

      context("automod_rule_update") do
        setup do
          @original = @rule.dup
          @rule.update_with!(@admin, name: "xxx", regex: "yyy", enabled: false)
        end

        should("format correctly for users") do
          CurrentUser.scoped(@user) do # rubocop:disable YiffSpace/CurrentOutsideOfRequests
            assert_matches(
              actions:     %w[automod_rule_update],
              text:        <<~TEXT.strip,
                Updated automod rule "xxx"
                Changed name from "#{@original.name}" to "xxx"
                Disabled
              TEXT
              subject:     @rule,
              name:        "xxx",
              old_name:    @original.name,
              enabled:     false,
              old_enabled: true,
            )
          end
        end

        should("format correctly for admins") do
          CurrentUser.scoped(@admin) do # rubocop:disable YiffSpace/CurrentOutsideOfRequests
            assert_matches(
              actions:     %w[automod_rule_update],
              text:        <<~TEXT.strip,
                Updated automod rule "xxx"
                Changed name from "#{@original.name}" to "xxx"
                Changed regex from [nodtext]#{@original.regex}[/nodtext] to [nodtext]yyy[/nodtext]
                Disabled
              TEXT
              subject:     @rule,
              name:        "xxx",
              old_name:    @original.name,
              regex:       "yyy",
              old_regex:   @original.regex,
              enabled:     false,
              old_enabled: true,
            )
          end
        end
      end
    end
  end
end
