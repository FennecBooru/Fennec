# frozen_string_literal: true

require("test_helper")

class ArchiveImportSubscriptionsControllerTest < ActionDispatch::IntegrationTest
  include(ActiveJob::TestHelper)

  context("The archive import subscriptions controller") do
    setup do
      @owner = create(:owner_user)
      @subscription = create(:archive_import_subscription, creator: @owner)
    end

    should("only be for the owner") do
      admin = create(:admin_user)
      get_auth(archive_import_subscriptions_path, admin)

      assert_response(:forbidden)
      post_auth(check_archive_import_subscription_path(@subscription), admin)

      assert_response(:forbidden)
    end

    should("list, create, edit, and delete subscriptions") do
      get_auth(archive_import_subscriptions_path, @owner)

      assert_response(:success)
      get_auth(new_archive_import_subscription_path, @owner)

      assert_response(:success)
      get_auth(edit_archive_import_subscription_path(@subscription), @owner)

      assert_response(:success)
      post_auth(archive_import_subscriptions_path, @owner, params: { archive_import_subscription: { query: "pool:5", interval_hours: 12, import_pools: "1" } })

      assert_redirected_to(archive_import_subscriptions_path)
      assert_equal([12, true], ArchiveImportSubscription.last.slice(:interval_hours, :import_pools).values)
      put_auth(archive_import_subscription_path(@subscription), @owner, params: { archive_import_subscription: { query: "wolf" } })

      assert_equal("wolf", @subscription.reload.query)
      delete_auth(archive_import_subscription_path(@subscription), @owner)

      assert_not(ArchiveImportSubscription.exists?(@subscription.id))
    end

    should("check a subscription now") do
      assert_enqueued_with(job: ArchiveImportJob) do
        post_auth(check_archive_import_subscription_path(@subscription), @owner)
      end

      assert_equal(@subscription, ArchiveImport.last.subscription)
    end
  end
end
