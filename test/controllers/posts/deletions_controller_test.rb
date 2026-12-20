# frozen_string_literal: true

require("test_helper")

module Posts
  class DeletionsControllerTest < ActionDispatch::IntegrationTest
    context("The post deletions controller") do
      setup do
        @admin = create(:admin_user)
        @janitor = create(:janitor_user)
        @user = create(:user)
        @post = create(:post, uploader: @user, tag_string: "foo")
        @post.delete!(@janitor.resolvable("127.0.0.2"), "first")
        @deletion = @post.current_deletion
      end

      context("index action") do
        should("render") do
          get(post_deletions_path)

          assert_response(:success)
          assert_select("tbody tr", 1)
        end

        should("only show undeleted posts when searching for them") do
          @post.undelete!(@admin)
          get(post_deletions_path)

          assert_select("tbody tr", 0)
          [{ is_undeleted: "true" }, { is_undeleted: "any" }, { post_id: @post.id }, { id: @deletion.id }].each do |search|
            get(post_deletions_path(search: search))

            assert_select("tbody tr", { count: 1 }, search.to_s)
          end
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::ANONYMOUS).get(post_deletions_path)
            access.gte(User::Levels::ANONYMOUS).json.get(post_deletions_path)
          end
        end

        context("search parameters") do
          subject { post_deletions_path }

          asserts do
            search(:reason_matches, "fir*").records { [@deletion] }
            search(:deleter_id).value { @janitor.id }.records { [@deletion] }
            search(:deleter_name).value { @janitor.name }.records { [@deletion] }
            search(:uploader_id).value { @user.id }.records { [@deletion] }
            search(:uploader_name).value { @user.name }.records { [@deletion] }
            search(:post_id).value { @post.id }.records { [@deletion] }
            search(:post_tags_match, "foo status:any").records { [@deletion] }
            search(:is_undeleted, "false").records { [@deletion] }
            search(:ip_addr, "127.0.0.2").records { [@deletion] }.user { @admin }
            search.shared.records { [@deletion] }
          end
        end
      end

      context("show action") do
        should("redirect to the listing") do
          get(post_deletion_path(@deletion))

          assert_redirected_to(post_deletions_path(search: { id: @deletion.id }))
        end

        should("only include ip addresses for admins") do
          get(post_deletion_path(@deletion, format: :json))

          assert_equal("first", response.parsed_body["reason"])
          assert_not_includes(response.parsed_body, "deleter_ip_addr")
          get_auth(post_deletion_path(@deletion, format: :json), @admin)

          assert_equal("127.0.0.2", response.parsed_body["deleter_ip_addr"])
        end
      end

      should("redirect the old listing") do
        get("/posts/deleted?user_id=#{@user.id}")

        assert_redirected_to(post_deletions_path(search: { uploader_id: @user.id }))
        get("/posts/deleted.json")

        assert_redirected_to(post_deletions_path(format: :json))
      end

      should("be in ip address searches") do
        get_auth(moderator_ip_addrs_path(search: { user_id: @janitor.id }), @admin)

        assert_response(:success)
        assert_select("a[href=?]", post_deletions_path(search: { ip_addr: "127.0.0.2", is_undeleted: "any" }))
      end

      should("only show previous deletions on the post to staff") do
        @post.undelete!(@admin)
        @post.delete!(@janitor, "second")
        get_auth(post_path(@post), @user)

        assert_select(".notice-deleted li", 1)
        assert_select(".notice-deleted li", text: /second/)
        get_auth(post_path(@post), @janitor)

        assert_select(".notice-deleted li", 2)
      end
    end
  end
end
