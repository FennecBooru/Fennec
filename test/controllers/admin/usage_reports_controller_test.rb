# frozen_string_literal: true

require("test_helper")

module Admin
  class UsageReportsControllerTest < ActionDispatch::IntegrationTest
    context("The admin usage reports controller") do
      setup do
        @owner = create(:owner_user)
        stub_env_config(:usage_reports_enabled, nil)
        stub_env_config(:usage_reports_secret, nil)
        stub_env_config(:usage_reports_allow_configure?, true)
        UsageReport.stubs(:available?).returns(true)
        stub_env_config(:usage_reports_endpoint, "https://usage.example.com/v1/fennec")
        UsageReport.stubs(:version).returns("6.1.8")
        @state = UsageReportState.instance
      end

      context("show action") do
        should("show exactly what's sent") do
          get_auth(admin_usage_report_path, @owner)

          assert_response(:success)
          assert_equal(JSON.parse(UsageReport.payload.to_json), JSON.parse(css_select("pre").first.text))
          assert_select("form[action='#{admin_config_path}'] input[name='config[enable_usage_reports]'][value=false]")
        end

        should("render without an endpoint") do
          UsageReport.unstub(:available?)
          stub_env_config(:usage_reports_endpoint, nil)
          get_auth(admin_usage_report_path, @owner)

          assert_response(:success)
          assert_match("nothing is sent", response.body)
          assert_select("#usage-report-notice", count: 0)
        end

        should("not offer to turn it off when it's on in the site's config") do
          stub_env_config(:usage_reports_enabled, true)
          get_auth(admin_usage_report_path, @owner)

          assert_response(:success)
          assert_match("Reports are on", response.body)
          assert_select("form[action='#{admin_config_path}']", count: 0)
          assert_select("#usage-report-notice", count: 0)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::OWNER).get(admin_usage_report_path)
          end
        end
      end

      context("the notice") do
        should("show for owners until it's dismissed") do
          get_auth(posts_path, create(:admin_user))

          assert_select("#usage-report-notice", count: 0)
          get_auth(posts_path, @owner)

          assert_select("#usage-report-notice", count: 1)
          put_auth(dismiss_admin_usage_report_path, @owner)
          get_auth(posts_path, @owner)

          assert_select("#usage-report-notice", count: 0)
        end

        should("not show when reports are off") do
          patch_auth(admin_config_path, @owner, params: { config: { enable_usage_reports: "false" } })

          assert_not(AdminConfig.uncached.enable_usage_reports)
          get_auth(posts_path, @owner)

          assert_select("#usage-report-notice", count: 0)
        end
      end

      context("send now action") do
        setup do
          @sent = stub_request(:post, "https://usage.example.com/v1/fennec/reports")
          @button = "form[action='#{send_now_admin_usage_report_path}']"
        end

        should("send the report in development") do
          Rails.env.stubs(:development?).returns(true)
          get_auth(admin_usage_report_path, @owner)

          assert_select(@button, count: 1)
          post_auth(send_now_admin_usage_report_path, @owner)

          assert_redirected_to(admin_usage_report_path)
          assert_requested(@sent, times: 1)
          assert_not_nil(@state.reload.last_sent_at)
        end

        should("show why it failed") do
          Rails.env.stubs(:development?).returns(true)
          @sent.to_return(status: 401)
          post_auth(send_now_admin_usage_report_path, @owner)

          assert_redirected_to(admin_usage_report_path)
          assert_match(/Failed to send.*401/, flash[:notice])
          assert_nil(@state.reload.last_sent_at)
        end

        should("do nothing outside of development, or when reports are off") do
          get_auth(admin_usage_report_path, @owner)

          assert_select(@button, count: 0)
          post_auth(send_now_admin_usage_report_path, @owner)
          Rails.env.stubs(:development?).returns(true)
          AdminConfig.any_instance.stubs(:enable_usage_reports).returns(false)
          post_auth(send_now_admin_usage_report_path, @owner)

          assert_redirected_to(admin_usage_report_path)
          assert_not_requested(@sent)
        end

        should("only be for owners") do
          Rails.env.stubs(:development?).returns(true)
          post_auth(send_now_admin_usage_report_path, create(:admin_user))

          assert_response(:forbidden)
          assert_not_requested(@sent)
        end
      end

      should("reset the id") do
        secret = @state.secret
        put_auth(reset_admin_usage_report_path, @owner)

        assert_redirected_to(admin_usage_report_path)
        assert_not_equal(secret, @state.reload.secret)
      end

      should("not reset an id from the config") do
        secret = @state.secret
        stub_env_config(:usage_reports_secret, "01" * 32)
        get_auth(admin_usage_report_path, @owner)

        assert_select("form[action='#{reset_admin_usage_report_path}']", count: 0)
        put_auth(reset_admin_usage_report_path, @owner)

        assert_redirected_to(admin_usage_report_path)
        assert_equal(secret, @state.reload.secret)
      end

      should("only reset the id and delete the sent reports when it's allowed") do
        secret = @state.secret
        reset_button = "form[action='#{reset_admin_usage_report_path}']"
        delete_button = "form[action='#{admin_usage_report_path}'] input[name=_method][value=delete]"
        get_auth(admin_usage_report_path, @owner)

        assert_select(reset_button, count: 1)
        assert_select(delete_button, count: 1)
        stub_env_config(:usage_reports_allow_configure?, false)
        get_auth(admin_usage_report_path, @owner)

        assert_select(reset_button, count: 0)
        assert_select(delete_button, count: 0)
        put_auth(reset_admin_usage_report_path, @owner)

        assert_redirected_to(admin_usage_report_path)
        delete_auth(admin_usage_report_path, @owner)

        assert_redirected_to(admin_usage_report_path)
        assert_equal(secret, @state.reload.secret)
        assert_not_requested(:delete, /usage\.example\.com/)
      end

      should("keep the id when the sent reports can't be deleted") do
        id = UsageReport.instance_id
        stub_request(:delete, "https://usage.example.com/v1/fennec/instances/#{id}").to_return(status: 500)
        delete_auth(admin_usage_report_path, @owner)

        assert_redirected_to(admin_usage_report_path)
        assert_equal(id, UsageReport.instance_id)
      end
    end
  end
end
