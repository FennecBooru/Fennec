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
      should("keep targets that aren't shown") do
        @rule.update!(targets: %w[comments private_messages])
        stub_admin_config(:enable_comments, false)
        get_auth(edit_automod_rule_path(@rule), @admin)

        assert_select("input[type=checkbox][value=comments]", count: 0)
        assert_select("input[type=hidden][value=comments]", count: 1)
        assert_select("input[type=checkbox][value=private_messages][checked]", count: 1)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).get { edit_automod_rule_path(@rule) }
        end
      end
    end

    context("create action") do
      should("work") do
        assert_difference(%w[AutomodRule.count ModAction.count], 1) do
          post_auth(automod_rules_path, @admin, params: { automod_rule: { name: "New", regex: "abc", targets: ["", "comments", "usernames"] } })
        end

        rule = AutomodRule.last

        assert_redirected_to(automod_rules_path)
        assert_equal(%w[comments usernames], rule.targets)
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
        put_auth(automod_rule_path(@rule), @admin, params: { automod_rule: { regex: "xyz", enabled: "0", targets: %w[private_messages] } })

        @rule.reload

        assert_equal("xyz", @rule.regex)
        assert_not(@rule.enabled?)
        assert_equal(%w[private_messages], @rule.targets)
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

    context("when automod is disabled") do
      setup do
        stub_admin_config(:enable_automod, false)
      end

      should("not be available") do
        assert_feature_unavailable([automod_rules_path, new_automod_rule_path, edit_automod_rule_path(@rule)], as: @admin)
        get_auth(tickets_path, @admin)

        assert_response(:success)
        assert_select("a[href='#{automod_rules_path}']", count: 0)
      end

      should("not check anything") do
        comment = create(:comment, body: "some forbidden word here")

        assert_no_enqueued_jobs(only: AutomodCheckJob) { AutomodRule.check_later(comment, %i[comments], comment.creator) }
        assert_no_difference("Ticket.count") { AutomodRule.check!(comment, %w[comments]) }
        stub_admin_config(:enable_automod, true)

        assert_difference("Ticket.count", 1) { AutomodRule.check!(comment, %w[comments]) }
      end
    end
  end
end
