# frozen_string_literal: true

require("test_helper")

class ArchiveImportSubscriptionTest < ActiveSupport::TestCase
  include(ActiveJob::TestHelper)

  context("An archive import subscription") do
    setup do
      @subscription = create(:archive_import_subscription, interval_hours: 6)
    end

    should("import its search, and then only what's new") do
      import = nil
      assert_enqueued_with(job: ArchiveImportJob) { import = @subscription.check! }

      assert_equal("e621", import.kind)
      assert_equal("fox", import.query)
      assert_equal(@subscription, import.subscription)

      import.update!(status: "completed")
      @subscription.checked!(50)
      @subscription.checked!(nil)

      assert_equal(50, @subscription.last_e621_id)
      assert_equal("fox id:>50", @subscription.check!.query)
    end

    should("be checked when it's due") do
      assert_predicate(@subscription, :due?)

      import = @subscription.check!

      assert_not_predicate(@subscription, :due?)

      import.update!(status: "completed")
      @subscription.update!(last_checked_at: 2.hours.ago)

      assert_not_predicate(@subscription, :due?)

      @subscription.update!(last_checked_at: 7.hours.ago)

      assert_difference("ArchiveImport.count", 1) { ArchiveImportSubscription.check_due! }
      assert_no_difference("ArchiveImport.count") { ArchiveImportSubscription.check_due! }
    end

    should("be checked every hour") do
      Post.document_store.stubs(:import_views)
      MediaAsset.stubs(:prune_expired!)
      ArchiveImportSubscription.expects(:check_due!).once
      Maintenance.hourly
    end
  end
end
