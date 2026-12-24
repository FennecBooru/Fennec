# frozen_string_literal: true

require("test_helper")

class UsageReportTest < ActiveSupport::TestCase
  ENDPOINT = "https://usage.example.com/v1/fennec"

  def compare_response(common)
    { behind_by: 1, ahead_by: 0, merge_base_commit: { sha: common } }.to_json
  end

  setup do
    stub_env_config(:usage_reports_enabled, nil)
    stub_env_config(:usage_reports_secret, nil)
    Rails.env.stubs(:production?).returns(true)
    stub_env_config(:usage_reports_endpoint, ENDPOINT)
    UsageReport.stubs(:version).returns("6.1.8")
    @state = UsageReportState.instance
  end

  context("enabled?") do
    should("be on by default") do
      assert_predicate(UsageReport, :enabled?)
    end

    should("be off when turned off, or without an endpoint") do
      AdminConfig.any_instance.stubs(:enable_usage_reports).returns(false)

      assert_not_predicate(UsageReport, :enabled?)
      AdminConfig.any_instance.unstub(:enable_usage_reports)
      stub_env_config(:usage_reports_endpoint, nil)

      assert_not_predicate(UsageReport, :enabled?)
    end
  end

  context("the enabled config") do
    should("default to only being on in production") do
      Rails.env.stubs(:production?).returns(false)

      assert_not_predicate(UsageReport, :enabled?)
    end

    should("not be set by default, and take the value from the environment") do
      Fennec::Config.any_instance.unstub(:usage_reports_enabled)
      previous = ENV.delete("FENNEC_USAGE_REPORTS_ENABLED")

      assert_nil(UsageReport.configured)
      { "true" => true, "false" => false }.each do |env, value|
        ENV["FENNEC_USAGE_REPORTS_ENABLED"] = env

        assert_equal(value, UsageReport.configured)
      end
    ensure
      ENV["FENNEC_USAGE_REPORTS_ENABLED"] = previous
    end

    should("always be on when true, without waiting") do
      stub_env_config(:usage_reports_enabled, true)
      Rails.env.stubs(:production?).returns(false)
      AdminConfig.any_instance.stubs(:enable_usage_reports).returns(false)

      assert_predicate(UsageReport, :enabled?)
      assert_not(UsageReport.show_notice?(create(:owner_user)))
      assert_enqueued_jobs(1, only: UsageReportJob) { UsageReport.enqueue! }
    end

    should("always be off when false") do
      stub_env_config(:usage_reports_enabled, false)

      assert_not_predicate(UsageReport, :enabled?)
    end

    should("decide if the setting can be changed") do
      owner = create(:owner_user)

      assert(AdminConfig.usable?(owner, :enable_usage_reports))
      [true, false].each do |value|
        stub_env_config(:usage_reports_enabled, value)

        assert_not(AdminConfig.usable?(owner, :enable_usage_reports))
      end
    end
  end

  context("enqueue!") do
    should("wait until the daily run after the notice starts showing") do
      assert_no_enqueued_jobs(only: UsageReportJob) { UsageReport.enqueue! }
      @state.update_column(:created_at, 1.day.ago)

      assert_enqueued_jobs(1, only: UsageReportJob) { UsageReport.enqueue! }
    end

    should("do nothing when turned off") do
      @state.update_column(:created_at, 1.day.ago)
      AdminConfig.any_instance.stubs(:enable_usage_reports).returns(false)

      assert_no_enqueued_jobs(only: UsageReportJob) { UsageReport.enqueue! }
    end
  end

  context("send!") do
    should("send the payload without the site's name") do
      stub_request(:post, "#{ENDPOINT}/reports").to_return(body: "{}")
      AdminConfig.any_instance.stubs(:app_name).returns("SecretBooru")
      stub_env_config(:domain, "secret.example.com")
      UsageReportJob.perform_now

      assert_requested(:post, "#{ENDPOINT}/reports") do |req|
        assert_equal("Fennec", req.headers["User-Agent"])
        assert_equal(UsageReport.payload.to_json, req.body)
        assert_no_match(/secret/i, req.body + req.headers.to_s)
        true
      end
      assert_not_nil(@state.reload.last_sent_at)
    end

    should("not send if it was turned off after being enqueued") do
      AdminConfig.any_instance.stubs(:enable_usage_reports).returns(false)
      UsageReportJob.perform_now

      assert_not_requested(:any, /usage\.example\.com/)
    end

    should("ignore failures") do
      stub_request(:post, "#{ENDPOINT}/reports").to_return(status: 500)

      assert_no_difference("ExceptionLog.count") { UsageReportJob.perform_now }
      stub_request(:post, "#{ENDPOINT}/reports").to_timeout

      assert_nothing_raised { UsageReportJob.perform_now }
      assert_nil(@state.reload.last_sent_at)
    end
  end

  context("delete!") do
    should("delete the reports and use a new id") do
      id = UsageReport.instance_id
      request = stub_request(:delete, "#{ENDPOINT}/instances/#{id}").to_return(status: 204)
      UsageReport.delete!

      assert_requested(request)
      assert_not_equal(id, UsageReport.instance_id)
    end
  end

  context("signing") do
    should("use the key that the id is from") do
      stub_request(:any, /usage\.example\.com/)
      id = UsageReport.instance_id
      public_key = OpenSSL::PKey.new_raw_public_key("ED25519", [id].pack("H*"))
      UsageReport.send!
      UsageReport.delete!

      { post: "reports", delete: "instances/#{id}" }.each do |method, path|
        assert_requested(method, "#{ENDPOINT}/#{path}") do |req|
          message = "#{req.headers['X-Timestamp']}\n#{method.upcase}\n/v1/fennec/#{path}\n#{req.body}"

          assert_in_delta(Time.now.to_i, req.headers["X-Timestamp"].to_i, 60)
          public_key.verify(nil, [req.headers["X-Signature"]].pack("H*"), message)
        end
      end
    end

    should("never send the secret") do
      stub_request(:post, "#{ENDPOINT}/reports")
      UsageReport.send!

      assert_requested(:post, "#{ENDPOINT}/reports") { |req| (req.body + req.headers.to_s).exclude?(@state.secret) }
    end
  end

  context("a configured secret") do
    should("be used instead of the random one") do
      stub_env_config(:usage_reports_secret, "01" * 32)
      id = "8a88e3dd7409f195fd52db2d3cba5d72ca6709bf1d94121bf3748801b40f6f5c"
      request = stub_request(:delete, "#{ENDPOINT}/instances/#{id}").to_return(status: 204)

      assert_equal(id, UsageReport.payload[:instance])
      UsageReport.delete!

      assert_requested(request)
      assert_equal(id, UsageReport.payload[:instance])
    end

    should("have to be 32 bytes of hex") do
      stub_env_config(:usage_reports_secret, "my-site")
      error = assert_raises(ArgumentError) { UsageReport.payload }

      assert_not_includes(error.message, "my-site")
    end
  end

  context("the data") do
    should("only have ranges instead of exact numbers") do
      data = UsageReport.data

      assert_equal(%w[<1k <100 <10GB], data.values_at(:posts, :users, :storage))
      assert_equal("1k-10k", UsageReport.range(UsageReport::POSTS, 1_000))
      assert_equal("1m+", UsageReport.range(UsageReport::POSTS, 5_000_000))
    end

    should("have the rails environment") do
      assert_equal("test", UsageReport.data[:environment])
    end

    should("list enabled features, but not ones from plugins") do
      AdminConfig.any_instance.stubs(:enable_pools).returns(false)
      features = UsageReport.features

      assert_includes(features, :forums)
      assert_not_includes(features, :pools)
      assert_not_includes(features, :example_stars)
    end
  end

  context("the plugins") do
    setup do
      @example = Fennec::Plugin.find("example")
      @plugin = Fennec::Plugin.new("bare", "/nonexistent") { authors("Someone") }
    end

    should("be listed with their versions") do
      Fennec::Plugin.stubs(:installed).returns([@example, @plugin])

      assert_equal({ "bare" => nil, "example" => "1.0.0" }, UsageReport.plugins)
      assert_includes(UsageReport.payload.to_json, '"plugins":{"bare":null,"example":"1.0.0"}')
    end

    should("not have ones that hide themselves, or that the site hides") do
      hidden = Fennec::Plugin.new("hidden", "/nonexistent") do
        authors("Someone")
        hide_from_usage_reports
      end
      Fennec::Plugin.stubs(:installed).returns([@example, @plugin, hidden])

      assert_equal(%w[bare example], UsageReport.plugins.keys)
      ENV["FENNEC_USAGE_REPORTS_HIDDEN_PLUGINS"] = "example,bare"

      assert_empty(UsageReport.plugins)
    ensure
      ENV.delete("FENNEC_USAGE_REPORTS_HIDDEN_PLUGINS")
    end
  end

  context("the version") do
    setup do
      UsageReport.unstub(:version)
      @commit = "9fd76b75cd45f478aae0edf98e69ac2c894ebad0"
      @git = stub(enabled?: true, local: stub(commit: @commit, tag: "6.1.8"), origin: stub(short_commit: "9fd76b75"))
      GitHelper.stubs(:instance).returns(@git)
      @url = "https://api.github.com/repos/FennecBooru/Fennec/compare/#{@commit}...master"
    end

    should("be the release when it's a public one") do
      stub_request(:get, @url).to_return(body: compare_response(@commit))

      assert_equal("6.1.8", UsageReport.version)
    end

    should("be the public commit a fork is based on") do
      stub_request(:get, @url).to_return(body: compare_response("1234567890abcdef"))

      assert_equal("12345678", UsageReport.version)
    end

    should("be left out for commits that aren't public") do
      stub_request(:get, @url).to_return(status: 404)

      assert_nil(UsageReport.version)
    end
  end
end
