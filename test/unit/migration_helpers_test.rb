# frozen_string_literal: true

require("test_helper")

class MigrationHelpersTest < ActiveSupport::TestCase
  def migration(&)
    Class.new(ActiveRecord::Migration[8.1], &).new
  end

  def assert_constraint(name)
    names = ActiveRecord::Base.connection.select_values("SELECT conname FROM pg_constraint WHERE conrelid = 'posts'::regclass AND contype = 'p'")

    assert_equal([name], names)
  end

  %i[rename_constraint rename_constraint_if_exists].each do |helper|
    should("be able to reverse #{helper}") do
      rename = migration { define_method(:change) { public_send(helper, :posts, "posts_pkey", "posts_test") } }
      rename.migrate(:up)

      assert_constraint("posts_test")
      rename.migrate(:down)

      assert_constraint("posts_pkey")
    end

    should("not swap the names of #{helper} in an explicit down") do
      rename = migration do
        define_method(:up) { public_send(helper, :posts, "posts_pkey", "posts_test") }
        define_method(:down) { public_send(helper, :posts, "posts_test", "posts_pkey") }
      end
      rename.migrate(:up)
      rename.migrate(:down)

      assert_constraint("posts_pkey")
    end
  end

  should("only rename constraints that exist with rename_constraint_if_exists") do
    rename = migration { define_method(:change) { rename_constraint_if_exists(:posts, "posts_missing", "posts_test") } }
    %i[up down].each { |direction| rename.migrate(direction) }

    assert_constraint("posts_pkey")
    error = assert_raises(ActiveRecord::StatementInvalid) do
      migration { define_method(:change) { rename_constraint(:posts, "posts_missing", "posts_test") } }.migrate(:up)
    end

    assert_match(/posts_missing/, error.message)
  end
end
