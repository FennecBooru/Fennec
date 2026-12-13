# frozen_string_literal: true

require("test_helper")

class AutomodRulesControllerTest < ActionDispatch::IntegrationTest
  context("The automod rules controller") do
    setup do
      @admin = create(:admin_user)
      @rule = create(:automod_rule)
    end

    context("index action") do
      should("render") do
        get_auth(automod_rules_path, @admin)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).get(automod_rules_path)
        end
      end
    end

    context("new action") do
      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).get(new_automod_rule_path)
        end
      end
    end

    context("edit action") do
      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).get { edit_automod_rule_path(@rule) }
        end
      end
    end

    context("create action") do
      should("work") do
        assert_difference(%w[AutomodRule.count ModAction.count], 1) do
          post_auth(automod_rules_path, @admin, params: { automod_rule: { name: "New", regex: "abc", comments: "1", usernames: "1" } })
        end

        rule = AutomodRule.last

        assert_redirected_to(automod_rules_path)
        assert_equal(%w[comments usernames], rule.applies_to)
      end

      should("not save an invalid regex") do
        assert_no_difference("AutomodRule.count") do
          post_auth(automod_rules_path, @admin, params: { automod_rule: { name: "New", regex: "[" } })
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).post(automod_rules_path).params { { automod_rule: { name: SecureRandom.hex(8), regex: "abc" } } }.success(:redirect)
        end
      end
    end

    context("update action") do
      should("work") do
        put_auth(automod_rule_path(@rule), @admin, params: { automod_rule: { regex: "xyz", enabled: "0", comments: "0", dmails: "1" } })

        @rule.reload

        assert_equal("xyz", @rule.regex)
        assert_not(@rule.enabled?)
        assert_equal(%w[dmails], @rule.applies_to)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).put { automod_rule_path(@rule) }.params { { automod_rule: { regex: "abc" } } }.success(:redirect)
        end
      end
    end

    context("destroy action") do
      should("work") do
        assert_difference("AutomodRule.count", -1) do
          delete_auth(automod_rule_path(@rule), @admin)
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).delete { automod_rule_path(create(:automod_rule)) }.success(:redirect)
        end
      end
    end
  end
end
