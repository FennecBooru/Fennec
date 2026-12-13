# frozen_string_literal: true

require("test_helper")

module Posts
  class ApprovalsControllerTest < ActionDispatch::IntegrationTest
    context("The post approvals controller") do
      setup do
        @approval = create(:post_approval)
      end

      context("index action") do
        should("render") do
          get(post_approvals_path)

          assert_response(:success)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::ANONYMOUS).get(post_approvals_path)
          end
        end

        context("search parameters") do
          subject { post_approvals_path }
          setup do
            PostApproval.delete_all
            @creator = create(:user)
            @admin = create(:admin_user)
            @post = create(:post, is_deleted: true, tag_string: "foo")
            @post_approval = create(:post_approval, post: @post, user: @creator, user_ip_addr: "127.0.0.2")
          end

          asserts do
            search(:post_id).value { @post.id }.records { [@post_approval] }
            search(:post_tags_match, "foo").records { [@post_approval] }
            search(:user_id).value { @creator.id }.records { [@post_approval] }
            search(:user_name).value { @creator.name }.records { [@post_approval] }
            search(:ip_addr, "127.0.0.2").records { [@post_approval] }.user { @admin }
            search.shared.records { [@post_approval] }
          end
        end
      end

      context("create action") do
        setup do
          @admin = create(:admin_user)
          @post = create(:post, is_pending: true)
        end

        should("work") do
          post_auth(post_approvals_path, @admin, params: { post_id: @post.id, format: :json })

          assert_response(:success)
          @post.reload

          assert_not(@post.reload.is_pending?)
          assert_predicate(@post.uploader.notifications.post_approve, :exists?)
        end

        context("access control") do
          asserts do
            access.levels([User::Levels::JANITOR, User::Levels::ADMIN, User::Levels::OWNER]).json.post(post_approvals_path).params { { post_id: @post.id } }
          end
        end

        should("not allow a non-admin approving their own post") do
          janitor = create(:janitor_user)
          own_post = create(:post, is_pending: true, uploader: janitor)
          post_auth(post_approvals_path, janitor, params: { post_id: own_post.id, format: :json })

          assert_response(:forbidden)
          assert_predicate(own_post.reload, :is_pending?)
          assert_nil(own_post.approver)
        end

        should("allow an admin to approve their own post") do
          own_post = create(:post, is_pending: true, uploader: @admin)
          post_auth(post_approvals_path, @admin, params: { post_id: own_post.id, format: :json })

          assert_response(:success)
          assert_not(own_post.reload.is_pending?)
          assert_nil(own_post.approver)
        end
      end

      context("destroy action") do
        setup do
          @admin = create(:admin_user)
          @post = create(:post, is_pending: true)
          @post.approve!(@admin)
        end

        should("work") do
          delete_auth(post_approval_path(@post), @admin, params: { format: :json })

          assert_response(:success)
          assert_predicate(@post.reload, :is_pending?)
          assert_predicate(@post.uploader.notifications.post_unapprove, :exists?)
        end

        should("not work if user is not approver") do
          delete_auth(post_approval_path(@post), create(:admin_user), params: { format: :json })

          assert_response(:bad_request)
          assert_not(@post.reload.is_pending?)
        end

        context("access control") do
          asserts do
            access do |builder|
              builder.levels([User::Levels::JANITOR, User::Levels::ADMIN, User::Levels::OWNER]).json.delete do |user|
                post = create(:post, is_pending: true)
                post.approve!(user)
                post_approval_path(post)
              end
            end
          end
        end
      end

      should("queue the config update job when approvals change") do
        assert_enqueued_with(job: AdminConfigUpdateJob, args: ["enable_post_approvals", false]) do
          AdminConfig.instance.update!(enable_post_approvals: false, updater: create(:admin_user))
        end
        assert_enqueued_with(job: AdminConfigUpdateJob, args: ["enable_post_approvals", true]) do
          AdminConfig.instance.update!(enable_post_approvals: true, updater: create(:admin_user))
        end
        assert_no_enqueued_jobs(only: AdminConfigUpdateJob) do
          AdminConfig.instance.update!(enable_signups: false, updater: create(:admin_user))
        end
      end

      should("not approve pending posts when approvals are on") do
        post = create(:post, is_pending: true)
        AdminConfigUpdateJob.perform_now("enable_post_approvals", true)
        # stale, approvals were turned back on before it ran
        AdminConfigUpdateJob.perform_now("enable_post_approvals", false)

        assert_predicate(post.reload, :is_pending?)
      end

      context("when approvals are disabled") do
        setup do
          stub_admin_config(:enable_post_approvals, false)
          @janitor = create(:janitor_user)
          @post = create(:post, is_pending: true)
        end

        should("not allow approving, unapproving, or disapproving") do
          post_auth(post_approvals_path(post_id: @post.id, format: :json), @janitor)

          assert_response(:forbidden)
          assert_predicate(@post.reload, :is_pending?)
          @post.update_columns(is_pending: false, approver_id: @janitor.id)
          delete_auth(post_approval_path(@post, format: :json), @janitor)

          assert_response(:forbidden)
          post_auth(post_disapprovals_path(format: :json), @janitor, params: { post_disapproval: { post_id: @post.id, reason: "other" } })

          assert_response(:forbidden)
        end

        should("hide the approvals and disapprovals") do
          get_auth(post_approvals_path, @janitor)

          assert_response(:not_implemented)
          get_auth(post_disapprovals_path, @janitor)

          assert_response(:not_implemented)
          get_auth(post_flags_path, @janitor)

          assert_response(:success)
          assert_select("th", text: "Approver", count: 0)
          get_auth(user_path(@janitor), @janitor)

          assert_response(:success)
          assert_select("span", text: "Approvals", count: 0)
        end

        should("still allow deleting and undeleting") do
          delete_auth(post_path(@post), @janitor, params: { reason: "test" })

          assert_predicate(@post.reload, :is_deleted?)
          put_auth(undelete_post_path(@post), @janitor, params: { format: :json })

          assert_not(@post.reload.is_deleted?)
        end

        should("upload posts as approved") do
          upload = create(:jpg_upload, uploader: create(:user, created_at: 2.weeks.ago), as_pending: true)

          assert_not(upload.post.is_pending?)
        end

        should("not put finished in progress posts into the queue") do
          @post.update_columns(is_pending: false, is_in_progress: true)
          @post.finish_in_progress!(@janitor)

          assert_not(@post.reload.is_pending?)
        end

        should("approve all pending posts") do
          deleted = create(:post, is_pending: true, is_deleted: true)
          AdminConfigUpdateJob.perform_now("enable_post_approvals", false)

          assert_not(@post.reload.is_pending?)
          assert_equal(User.system, @post.approver)
          assert_predicate(deleted.reload, :is_pending?)
        end

        should("not show approval controls") do
          get_auth(post_path(@post), @janitor)

          assert_select(".approve-post-link", count: 0)
          assert_select(".disapprove-post-link", count: 0)
          assert_select("#janitor-toolbar-toggle", count: 0)
        end
      end
    end
  end
end
