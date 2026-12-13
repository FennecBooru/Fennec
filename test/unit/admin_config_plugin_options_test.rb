# frozen_string_literal: true

require("test_helper")

class AdminConfigPluginOptionsTest < ActionDispatch::IntegrationTest
  setup do
    @options = AdminConfig.plugin_options
    @owner = create(:owner_user)
    AdminConfig.define_option("enable_test_stars", type: :boolean, default: true, category: "Stars", hint: "Some hint")
    AdminConfig.define_option("test_star_limit", type: :integer, default: 5, category: "Action Limits")
    AdminConfig.define_option("test_star_name", type: :text, default: "star")
  end

  teardown do
    @options_added = AdminConfig.plugin_options.keys - @options.keys
    AdminConfig.plugin_options = @options
    @options_added.each { |name| [name, "#{name}?", "#{name}="].each { |method| AdminConfig.remove_method(method) } }
    AdminConfig.delete_cache
  end

  should("be read like other options") do
    assert_predicate(AdminConfig, :enable_test_stars?)
    assert_equal(5, AdminConfig.test_star_limit)
    assert_equal(5, AdminConfig.get(:test_star_limit))
    assert_equal("star", AdminConfig.instance.test_star_name)
    stub_admin_config(:enable_test_stars, false)

    assert_not(AdminConfig.enable_test_stars?)
  end

  should("be editable on the config page") do
    get_auth(admin_config_path, @owner)

    assert_select("th.section-header", text: "Stars", count: 1)
    assert_select("th.section-header", text: "Action Limits", count: 1)
    assert_select("input[type=checkbox][name='config[enable_test_stars]'][checked]")
    assert_select("input[name='config[test_star_limit]'][value='5']")

    assert_difference("StaffAuditLog.count", 1) do
      put_auth(admin_config_path, @owner, params: { config: { enable_test_stars: "false", test_star_limit: "7", plugin_settings: { test_star_name: "bad" } } })
    end
    config = AdminConfig.uncached

    assert_not(config.enable_test_stars?)
    assert_equal({ "enable_test_stars" => false, "test_star_limit" => 7 }, config.plugin_settings)
    get_auth(admin_config_path(format: :json), @owner)

    assert_equal(7, response.parsed_body["test_star_limit"])
    assert_equal("star", response.parsed_body["test_star_name"])
    assert_not_includes(response.parsed_body.keys, "plugin_settings")
  end

  should("be overridable with env variables") do
    ENV["FENNEC_ADMIN_CONFIG_TEST_STAR_LIMIT"] = "9"

    assert_equal(9, AdminConfig.test_star_limit)
    assert_not(AdminConfig.usable?(@owner, :test_star_limit))
    assert(AdminConfig.usable?(@owner, :test_star_name))
  ensure
    ENV.delete("FENNEC_ADMIN_CONFIG_TEST_STAR_LIMIT")
  end

  should("not replace existing options") do
    assert_raises(ArgumentError) { AdminConfig.define_option("test_star_limit", type: :integer, default: 1) }
    assert_raises(ArgumentError) { AdminConfig.define_option("safe_app_name", type: :text, default: "") }
    assert_raises(ArgumentError) { AdminConfig.define_option("test_other", type: :date, default: "") }
  end
end
