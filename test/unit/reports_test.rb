# frozen_string_literal: true

require("test_helper")

class ReportsTest < ActiveSupport::TestCase
  context("Reports") do
    setup do
      Reports.stubs(:configured?).returns(true)
    end

    should("be enabled when configured") do
      assert_predicate(Reports, :enabled?)
      assert_predicate(Reports, :view_tracking_enabled?)
      assert_predicate(Reports, :search_tracking_enabled?)
      assert_predicate(Reports, :api_key_usage_tracking_enabled?)
    end

    should("disable everything when reports are disabled") do
      stub_admin_config(:enable_reports, false)

      assert_not(Reports.enabled?)
      assert_not(Reports.view_tracking_enabled?)
      assert_not(Reports.search_tracking_enabled?)
      assert_not(Reports.api_key_usage_tracking_enabled?)
      assert_equal(0, Reports.get_post_views(1))
      assert_equal([], Reports.get_post_searches_rank(Time.now))
    end

    should("disable each kind of tracking separately") do
      stub_admin_config(:enable_view_tracking, false)
      stub_admin_config(:enable_api_key_usage_tracking, false)

      assert_not(Reports.view_tracking_enabled?)
      assert_predicate(Reports, :search_tracking_enabled?)
      assert_not(Reports.api_key_usage_tracking_enabled?)
      Reports.expects(:post).never

      assert_not(Reports.log_api_key_usage(1, "posts", "index", "GET", "/posts.json", "127.0.0.1"))
    end

    context("when the server is down") do
      setup do
        Reports.stubs(:request).raises(Faraday::ConnectionFailed, "down")
      end

      should("log the error and return the fallback") do
        assert_difference("ExceptionLog.count", 1) do
          assert_equal(0, Reports.get_post_views(1, unique: true))
        end
        assert_equal({ "post_id" => 1, "date" => nil, "unique" => true }, ExceptionLog.last.extra_params["args"])
      end

      should("not raise when logging api key usage") do
        assert_not(Reports.log_api_key_usage(1, "posts", "index", "GET", "/posts.json", "127.0.0.1"))
      end

      should("return unhealthy stats") do
        assert_not(Reports.get_stats["healthy"])
      end
    end

    context("#get_views_for_posts") do
      should("not query ClickHouse when reports are disabled") do
        stub_admin_config(:enable_reports, false)
        ClickHouse.expects(:connection).never

        assert_equal({}, Reports.get_views_for_posts([1, 2]))
      end

      should("not query ClickHouse without posts") do
        ClickHouse.expects(:connection).never

        assert_equal({}, Reports.get_views_for_posts([]))
      end

      should("log the error and return nothing when ClickHouse is down") do
        ClickHouse.stubs(:connection).raises(ClickHouse::NetworkException, "down")

        assert_difference("ExceptionLog.count", 1) do
          assert_equal({}, Reports.get_views_for_posts([1, 2]))
        end
      end
    end

    should("not be enabled without a server") do
      Reports.unstub(:configured?)

      assert_not(Reports.enabled?)
    end
  end
end
