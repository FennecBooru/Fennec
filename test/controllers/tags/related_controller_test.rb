# frozen_string_literal: true

require("test_helper")

module Tags
  class RelatedControllerTest < ActionDispatch::IntegrationTest
    context("The related tags controller") do
      context("show action") do
        should("work") do
          get_auth(related_tags_path, create(:user), params: { query: "touhou" })

          assert_response(:success)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::REJECTED).get(related_tags_path)
            access.gte(User::Levels::REJECTED).json.get(related_tags_path)
          end
        end
      end

      context("throttling") do
        setup do
          Fennec.config.stubs(:disable_throttles).returns(false)
          @user = create(:user)
          @tags = (1..25).map { |n| "tag_#{n}" }.join(" ")
        end

        should("count each tag looked up") do
          stub_admin_config(:related_tag_limit, { User::Levels::ANONYMOUS => 30 })
          post_auth(bulk_related_tags_path, @user, params: { query: @tags, format: :json })

          assert_response(:success)
          get_auth(related_tags_path, @user, params: { search: { query: "aaa" }, format: :json })

          assert_response(:success)
          get_auth(related_tags_path, @user, params: { search: { query: "aaa" }, format: :json })

          assert_response(:success)

          stub_admin_config(:related_tag_limit, { User::Levels::ANONYMOUS => 27 })
          get_auth(related_tags_path, @user, params: { search: { query: "aaa" }, format: :json })

          assert_response(:too_many_requests)
        end

        should("not limit levels set to -1") do
          stub_admin_config(:related_tag_limit, { User::Levels::ANONYMOUS => 10, User::Levels::MEMBER => -1 })
          2.times do
            post_auth(bulk_related_tags_path, @user, params: { query: @tags, format: :json })

            assert_response(:success)
          end
        end
      end
    end
  end
end
