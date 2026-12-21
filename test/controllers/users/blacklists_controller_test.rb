# frozen_string_literal: true

require("test_helper")

module Users
  class BlacklistsControllerTest < ActionDispatch::IntegrationTest
    context("The blacklists controller") do
      setup do
        @user = create(:user, blacklisted_tags: "aaaa")
        @post = create(:post, tag_string: "aaaa bbbb")
        @other = create(:post, tag_string: "cccc")
      end

      context("show action") do
        should("return the filters and matches") do
          get_auth(users_blacklist_path, @user, params: { post_ids: "#{@post.id},#{@other.id}", format: :json })

          assert_response(:success)
          assert_equal("aaaa", response.parsed_body["blacklisted_tags"])
          assert_equal(["aaaa"], response.parsed_body["filters"].pluck("text"))
          assert_equal({ @post.id.to_s => [0], @other.id.to_s => [] }, response.parsed_body["matches"])
        end
      end

      context("update action") do
        should("save the blacklist and return the new matches") do
          put_auth(users_blacklist_path, @user, params: { blacklisted_tags: "cccc\nbbbb", post_ids: "#{@post.id},#{@other.id}", format: :json })

          assert_response(:success)
          assert_equal("cccc\nbbbb", @user.reload.blacklisted_tags)
          assert_equal(%w[cccc bbbb], response.parsed_body["filters"].pluck("text"))
          assert_equal({ @post.id.to_s => [1], @other.id.to_s => [0] }, response.parsed_body["matches"])
        end

        should("keep anonymous blacklists in a cookie") do
          put(users_blacklist_path, params: { blacklisted_tags: "cccc", post_ids: @other.id.to_s, format: :json })

          assert_response(:success)
          assert_equal("cccc", cookies[PostBlacklist::ANONYMOUS_COOKIE])
          assert_equal({ @other.id.to_s => [0] }, response.parsed_body["matches"])
        end

        should("reject anonymous blacklists that are too long for a cookie") do
          put(users_blacklist_path, params: { blacklisted_tags: "a" * 4000, format: :json })

          assert_response(:unprocessable_content)
        end
      end
    end
  end
end
