# frozen_string_literal: true

require("test_helper")

class UserTest < ActiveSupport::TestCase
  context("A user") do
    setup do
      # stubbed to true in test_helper.rb
      stub_env_config(:disable_throttles, false)
      @user = create(:user)
      @admin = create(:admin_user)
    end

    should("only make the first user an owner in development") do
      User.where(level: User::Levels::OWNER).delete_all

      assert_equal(User::Levels::MEMBER, create(:user).level)
      Rails.env.stubs(:development?).returns(true)

      assert_equal(User::Levels::OWNER, create(:user).level)
      assert_equal(User::Levels::MEMBER, create(:user).level)
    end

    should("not validate if the originating ip address is banned") do
      create(:ip_ban, ip_addr: "1.2.3.4")

      assert_raises(ActiveRecord::RecordInvalid) do
        CurrentUser.scoped(User.anonymous, "1.2.3.4") do # rubocop:disable YiffSpace/CurrentOutsideOfRequests
          create(:user, last_ip_addr: "1.2.3.4")
        end
      end
    end

    should("limit post uploads") do
      assert_equal(:REJ_UPLOAD_NEWBIE, @user.can_upload_with_reason)
      @user.update_columns(created_at: 15.days.ago, base_upload_limit: 2)

      assert(@user.can_upload_with_reason)
      assert_equal(2, @user.upload_limit)

      create_list(:post, @user.base_upload_limit - 1, uploader: @user, is_pending: true)

      @user = User.find(@user.id).resolvable

      assert_equal(1, @user.upload_limit)
      assert(@user.can_upload_with_reason)
      create(:post, uploader: @user, is_pending: true)
      @user = User.find(@user.id)

      assert_equal(:REJ_UPLOAD_LIMIT, @user.can_upload_with_reason)
    end

    should("limit comment votes") do
      # allow creating one more comment than votes so creating a vote can fail later on
      stub_admin_config(:comment_vote_limit, 1)
      stub_admin_config(:comment_limit, AdminConfig.instance.comment_vote_limit + 1)

      assert_equal(:REJ_NEWBIE, @user.can_comment_vote_with_reason)
      @user.update_column(:created_at, 1.year.ago)
      user2 = create(:user, created_at: 1.year.ago)

      comments = create_list(:comment, AdminConfig.instance.comment_vote_limit, creator: user2)
      comments.each { |c| VoteManager::Comments.vote!(comment: c, user: @user, score: -1, ip_addr: "127.0.0.1") }

      assert_equal(:REJ_LIMITED, @user.can_comment_vote_with_reason)

      comment = create(:comment, creator: user2)
      assert_raises(ActiveRecord::RecordInvalid) do
        VoteManager::Comments.vote!(comment: comment, user: @user, score: -1, ip_addr: "127.0.0.1")
      end

      CommentVote.update_all("created_at = '1990-01-01'")

      assert(@user.can_comment_vote_with_reason)
    end

    should("limit comments") do
      stub_admin_config(:comment_limit, 2)

      assert_equal(:REJ_NEWBIE, @user.can_comment_with_reason)
      @user.update_column(:level, User::Levels::TRUSTED)

      assert(@user.can_comment_with_reason)
      @user.update_column(:level, User::Levels::MEMBER)
      @user.update_column(:created_at, 1.year.ago)

      assert(@user.can_comment_with_reason)
      create_list(:comment, AdminConfig.instance.comment_limit, creator: @user)

      assert_equal(:REJ_LIMITED, @user.can_comment_with_reason)
    end

    should("limit forum post/topics") do
      assert_equal(:REJ_NEWBIE, @user.can_forum_post_with_reason)
      @user.update_column(:created_at, 1.year.ago)
      topic = create(:forum_topic, creator: @user)
      # Creating a topic automatically creates a post
      (AdminConfig.instance.comment_limit - 1).times do
        create(:forum_post, topic_id: topic.id, creator: @user)
      end

      assert_equal(:REJ_LIMITED, @user.can_forum_post_with_reason)
    end

    should("verify") do
      assert_predicate(@user, :is_verified?)
      @user = create(:user)
      @user.mark_unverified!(@admin)

      assert_not(@user.is_verified?)
      assert_nothing_raised { @user.mark_verified!(@admin) }
      assert_predicate(@user, :is_verified?)
    end

    should("authenticate") do
      assert(User.authenticate(@user.name, "password"), "Authentication should have succeeded")
      assert_not(User.authenticate(@user.name, "password2"), "Authentication should not have succeeded")
    end

    should("authenticate with the name in another case or with spaces") do
      user = create(:user, name: "some_user")

      assert_equal(user, User.authenticate("Some User", "password"))
    end

    should("check a password for names that don't exist") do
      User.placeholder_password
      BCrypt::Engine.expects(:hash_secret).once.returns("")

      assert_nil(User.authenticate("does_not_exist", "password"))
    end

    context("with an invalidated password") do
      setup do
        @user.invalidate_password!
      end

      should("only say it has to be reset to someone that knows the old password") do
        assert_raises(User::PasswordResetRequiredError) { User.authenticate(@user.name, "password") }
        assert_nil(User.authenticate(@user.name, "password2"))
      end

      should("keep the old password when invalidated again") do
        assert_no_changes(-> { @user.reload.bcrypt_password_hash }) { @user.invalidate_password! }
      end

      should("authenticate again after a reset") do
        @user.upgrade_password("password3")

        assert_equal(@user, User.authenticate(@user.name, "password3"))
        assert_nil(User.authenticate(@user.name, "password"))
      end

      should("not say anything without an old password") do
        @user.update_columns(bcrypt_password_hash: "*AC*")

        assert_nil(User.authenticate(@user.name, "password"))
      end
    end

    should("normalize its level") do
      user = create(:user, level: User::Levels::ADMIN)

      assert_predicate(user, :is_moderator?)
      assert_predicate(user, :is_trusted?)

      user = create(:user, level: User::Levels::MODERATOR)

      assert_not(user.is_admin?)
      assert_predicate(user, :is_moderator?)
      assert_predicate(user, :is_trusted?)

      user = create(:user, level: User::Levels::TRUSTED)

      assert_not(user.is_admin?)
      assert_not(user.is_moderator?)
      assert_predicate(user, :is_trusted?)

      user = create(:user)

      assert_not(user.is_admin?)
      assert_not(user.is_moderator?)
      assert_not(user.is_trusted?)
    end

    context("name") do
      should("be #{AdminConfig.instance.anonymous_user_name} given an invalid user id") do
        assert_equal(AdminConfig.instance.anonymous_user_name, User.id_to_name(-1))
      end

      should("not contain whitespace") do
        # U+2007: https://en.wikipedia.org/wiki/Figure_space
        user = build(:user, name: "foo\u2007bar")
        user.save

        assert_equal(["Name must contain only alphanumeric characters, hypens, apostrophes, tildes and underscores"], user.errors.full_messages)
      end

      should("not contain a colon") do
        user = build(:user, name: "a:b")
        user.save

        assert_equal(["Name must contain only alphanumeric characters, hypens, apostrophes, tildes and underscores"], user.errors.full_messages)
      end

      should("not begin with an underscore") do
        user = build(:user, name: "_x")
        user.save

        assert_equal(["Name must not begin with a special character", "Name cannot begin or end with an underscore"], user.errors.full_messages)
      end

      should("not end with an underscore") do
        user = build(:user, name: "x_")
        user.save

        assert_equal(["Name cannot begin or end with an underscore"], user.errors.full_messages)
      end

      should("be fetched given a user id") do
        @user = create(:user)

        assert_equal(@user.name, User.id_to_name(@user.id))
      end

      should("be updated") do
        @user = create(:user)
        @user.update_attribute(:name, "danzig")

        assert_equal(@user.name, User.id_to_name(@user.id))
      end
    end

    context("ip address") do
      setup do
        @user = create(:user)
      end

      context("in the json representation") do
        should("not appear") do
          assert_no_match(/addr/, @user.to_json)
        end
      end
    end

    context("password") do
      should("match the confirmation") do
        @user = create(:user)
        @user.old_password = "password"
        @user.password = "zugzug5"
        @user.password_confirmation = "zugzug5"
        @user.save
        @user.reload

        assert(User.authenticate(@user.name, "zugzug5"), "Authentication should have succeeded")
      end

      should("fail if the confirmation does not match") do
        @user = create(:user)
        @user.password = "zugzug6"
        @user.password_confirmation = "zugzug5"
        @user.save

        assert_equal(["Password confirmation doesn't match Password"], @user.errors.full_messages)
      end

      should("not be too short") do
        @user = create(:user)
        @user.password = "x5"
        @user.password_confirmation = "x5"
        @user.save

        assert_equal(["Password is too short (minimum is 6 characters)"], @user.errors.full_messages)
      end

      # should "not change the password if the password and old password are blank" do
      #   @user = create(:user, password: "567890", password_confirmation: "567890")
      #   @user.update(:password => "", :old_password => "")
      #   assert(@user.bcrypt_password == "567890")
      # end

      # should "not change the password if the old password is incorrect" do
      #   @user = create(:user, password: "567890", password_confirmation: "567890")
      #   @user.update(:password => "123456", :old_password => "abcdefg")
      #   assert(@user.bcrypt_password == "567890")
      # end

      # should "not change the password if the old password is blank" do
      #   @user = create(:user, password: "567890", password_confirmation: "567890")
      #   @user.update(:password => "123456", :old_password => "")
      #   assert(@user.bcrypt_password == "567890")
      # end

      # should "change the password if the old password is correct" do
      #   @user = create(:user, password: "567890", password_confirmation: "567890")
      #   @user.update(:password => "123456", :old_password => "567890")
      #   assert(@user.bcrypt_password == "123456")
      # end

      context("in the json representation") do
        setup do
          @user = create(:user)
        end

        should("not appear") do
          assert_no_match(/password/, @user.to_json)
        end
      end
    end

    context("that might be a sock puppet") do
      setup do
        @user = create(:user, last_ip_addr: "127.0.0.2")
        stub_admin_config(:enable_sock_puppet_validation, true)
      end

      should("not validate") do
        CurrentUser.scoped(User.anonymous, "127.0.0.2") do # rubocop:disable YiffSpace/CurrentOutsideOfRequests
          @user = build(:user)
          @user.save

          assert_equal(["Last ip addr was used recently for another account and cannot be reused for another day"], @user.errors.full_messages)
        end
      end
    end

    context("that might have a banned email") do
      setup do
        @blacklist = create(:email_blacklist, domain: ".xyz", reason: "what")
      end

      should("not validate") do
        @user = build(:user)
        @user.email = "what@mine.xyz"
        @user.save

        assert_equal(["Email address may not be used"], @user.errors.full_messages)
      end
    end

    context("when searched by name") do
      should("match wildcards") do
        user1 = create(:user, name: "foo")
        user2 = create(:user, name: "foobar")
        user3 = create(:user, name: "bar123baz")

        assert_equal([user2.id, user1.id], User.search_current({ name_matches: "foo*" }).map(&:id))
        assert_equal([user2.id], User.search_current({ name_matches: "foo*bar" }).map(&:id))
        assert_equal([user3.id], User.search_current({ name_matches: "bar*baz" }).map(&:id))
      end
    end

    context("consuming an mfa code") do
      setup do
        @user = create(:user_with_mfa)
        # a second copy stands in for a concurrent request that loaded the user before the code was used
        @stale = User.find(@user.id)
        @stale.mfa
      end

      should("only accept a totp code once") do
        code = @user.mfa.code

        assert_equal(:totp, @user.consume_mfa_code!(code))
        assert_nil(@stale.consume_mfa_code!(code))
      end

      should("only accept a backup code once") do
        code = @user.backup_codes.first

        assert_equal(:backup, @user.consume_mfa_code!(code))
        assert_nil(@stale.consume_mfa_code!(code))
        assert_not_includes(@user.reload.backup_codes, code)
      end

      should("reject a wrong code") do
        assert_nil(@user.consume_mfa_code!("000000"))
      end
    end

    context("when fixing counts") do
      should("not raise") do
        assert_nothing_raised { @user.refresh_counts! }
      end
    end

    should("create a pending user approval after creation") do
      assert_difference("UserApproval.count", 1) do
        @restricted = create(:restricted_user)
      end
      @approval = UserApproval.last

      assert_equal("pending", @approval.status)
      assert_equal(@restricted.id, @approval.user_id)
    end
  end
end
