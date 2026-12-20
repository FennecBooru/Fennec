# frozen_string_literal: true

require("test_helper")

class AutomodRuleTest < ActiveSupport::TestCase
  context("An automod rule") do
    setup do
      @user = create(:user)
    end

    context("validation") do
      should("reject invalid regexes") do
        rule = build(:automod_rule, regex: "[")

        assert_not(rule.valid?)
        assert_match(/is invalid/, rule.errors[:regex].first)
      end

      should("reject slow regexes") do
        rule = build(:automod_rule)
        rule.stubs(:compile).returns(stub.tap { |regex| regex.stubs(:match?).raises(Regexp::TimeoutError) })

        assert_not(rule.valid?)
        assert_includes(rule.errors[:regex], "takes too long to match")
      end

      should("require a unique name") do
        create(:automod_rule, name: "Spam")

        assert_not(build(:automod_rule, name: "spam").valid?)
      end
    end

    should("only allow known targets, but keep ones that are already set") do
      rule = create(:automod_rule)

      assert_not(rule.update(targets: %w[comments unknown]))
      rule.reload.update_columns(targets: %w[comments unknown])

      assert(rule.update(targets: %w[private_messages unknown]))
      assert_nil(AutomodTarget.text_for(@user, "unknown"))
    end

    should("check targets added by plugins") do
      definitions = AutomodTarget.definitions
      AutomodTarget.define("mascots", text: ->(mascot) { mascot.artist_name })
      create(:automod_rule, targets: %w[mascots])
      mascot = create(:mascot, artist_name: "forbidden_word")
      names = TicketType.names
      TicketType.stubs(:names).returns(names + %w[Mascot])

      assert_raises(ArgumentError) { AutomodTarget.define("mascots", text: -> {}) }
      assert_difference("Ticket.count", 1) { AutomodRule.check!(mascot, %w[mascots]) }
    ensure
      AutomodTarget.definitions = definitions
    end

    should("match case insensitively") do
      rule = build(:automod_rule)

      matched = rule.match?("some FORBIDDEN  Word here")

      assert(matched)
      assert_not(rule.match?("nothing to see"))
    end

    context("checking records") do
      setup do
        @rule = create(:automod_rule, description: "Bad words", targets: AutomodTarget.names)
      end

      should("open a ticket for a matching comment") do
        comment = nil
        assert_difference("Ticket.count", 1) do
          perform_enqueued_jobs(only: AutomodCheckJob) do
            comment = create(:comment, creator: @user, body: "a forbidden word")
          end
        end

        ticket = Ticket.last

        assert_equal(comment, ticket.model)
        assert_equal(User.system.id, ticket.creator_id)
        assert_equal(@user.id, ticket.accused_id)
        assert_equal("AutoMod: #{@rule.name}\nBad words", ticket.reason)
      end

      should("check edited comments") do
        comment = create(:comment, creator: @user, body: "fine")

        assert_difference("Ticket.count", 1) do
          perform_enqueued_jobs(only: AutomodCheckJob) do
            comment.update!(body: "a forbidden word")
          end
        end
      end

      should("open a ticket for a matching forum post") do
        assert_difference("Ticket.count", 1) do
          perform_enqueued_jobs(only: AutomodCheckJob) do
            create(:forum_post, creator: @user, body: "a forbidden word")
          end
        end
      end

      should("open a ticket for a matching private message title") do
        assert_difference("Ticket.count", 1) do
          perform_enqueued_jobs(only: AutomodCheckJob) do
            create(:private_message, from: @user, title: "forbidden word")
          end
        end
      end

      should("open a ticket for a matching username") do
        assert_difference("Ticket.count", 1) do
          perform_enqueued_jobs(only: AutomodCheckJob) do
            create(:user, name: "forbidden_word")
          end
        end
      end

      should("open a ticket for matching profile text") do
        assert_difference("Ticket.count", 1) do
          perform_enqueued_jobs(only: AutomodCheckJob) do
            @user.update!(profile_artinfo: "a forbidden word")
          end
        end
      end

      should("only check the targets a rule applies to") do
        @rule.update!(targets: @rule.targets - %w[comments])

        assert_no_difference("Ticket.count") do
          perform_enqueued_jobs(only: AutomodCheckJob) do
            create(:comment, creator: @user, body: "a forbidden word")
          end
        end
      end

      should("skip disabled rules") do
        @rule.update!(enabled: false)

        assert_no_enqueued_jobs(only: AutomodCheckJob) do
          create(:comment, creator: @user, body: "a forbidden word")
        end
      end

      should("skip content from the system user") do
        to = create(:user)

        assert_no_enqueued_jobs(only: AutomodCheckJob) do
          create(:private_message, from: User.system, to: to, title: "forbidden word")
        end
      end

      should("not open a second ticket while one is active") do
        comment = nil
        perform_enqueued_jobs(only: AutomodCheckJob) do
          comment = create(:comment, creator: @user, body: "a forbidden word")
        end

        assert_no_difference("Ticket.count") do
          AutomodRule.check!(comment, %w[comments])
        end
      end

      should("not count towards the spam autoban") do
        2.times do
          perform_enqueued_jobs(only: AutomodCheckJob) do
            create(:comment, creator: @user, body: "a forbidden word")
          end
        end

        assert_equal(2, Ticket.where(accused: @user).count)
        assert_not(SpamDetector.is_spammer?(@user))
      end
    end
  end
end
