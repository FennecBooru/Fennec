# frozen_string_literal: true

require("test_helper")

class ApplicationRecordTest < ActiveSupport::TestCase
  context("ApplicationRecord") do
    setup do
      @user = create(:user)
      @tags = create_list(:tag, 3, post_count: 1)
    end

    context("#search") do
      should("support the id param") do
        assert_equal([@tags.first], Tag.search({ id: @tags.first.id.to_s }, @user))
      end

      should("support ranges in the id param") do
        assert_equal(@tags.reverse, Tag.search({ id: ">=1" }, @user))
        assert_equal(@tags.reverse, Tag.search({ id: "#{@tags[0].id}..#{@tags[2].id}" }, @user))
        assert_equal(@tags.reverse, Tag.search({ id: @tags.map(&:id).join(",") }, @user))
      end

      should("support the created_at and updated_at params") do
        assert_equal(@tags.reverse, Tag.search({ created_at: ">=#{@tags.first.created_at}" }, @user))
        assert_equal(@tags.reverse, Tag.search({ updated_at: ">=#{@tags.first.updated_at}" }, @user))
      end
    end

    context("#with_timeout") do
      setup do
        Rails.env.stubs(:test?).returns(false)
        @original = Post.get_statement_timeout
      end

      should("return the default value when the query times out") do
        result = Post.with_timeout(10, :timed_out) do
          Post.transaction(requires_new: true) { Post.connection.execute("SELECT pg_sleep(1)") }
        end

        assert_equal(:timed_out, result)
        assert_equal(@original, Post.get_statement_timeout)
      end

      should("raise other errors") do
        assert_raises(ActiveRecord::RecordNotUnique) do
          Post.with_timeout(1_000) { raise(ActiveRecord::RecordNotUnique) }
        end
        assert_equal(@original, Post.get_statement_timeout)
      end

      should("keep the original error when the transaction fails") do
        Post.transaction(requires_new: true) do
          error = assert_raises(ActiveRecord::StatementInvalid) do
            Post.with_timeout(1_000) { Post.connection.execute("SELECT 1/0") }
          end
          assert_match("division by zero", error.message)
          raise(ActiveRecord::Rollback)
        end
      end
    end
  end
end
