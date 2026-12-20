# frozen_string_literal: true

require("test_helper")

class AdminConfigPluginOptionsTest < ActionDispatch::IntegrationTest
  setup do
    @options = AdminConfig.plugin_options
    @owner = create(:owner_user)
    AdminConfig.define_option("enable_test_stars", type: :boolean, default: true, category: "Stars", hint: "Some hint")
    AdminConfig.define_option("test_star_limit", type: :integer, default: 5, category: "Action Limits")
    AdminConfig.define_option("test_star_name", type: :text, default: "star")
    AdminConfig.define_option("test_star_size", type: :object, default: { "max" => 10, "min" => 1 })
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
      put_auth(admin_config_path, @owner, params: { config: { enable_test_stars: "false", test_star_limit: "7", test_star_name: "comet", plugin_settings: { test_star_name: "bad" } } })
    end
    config = AdminConfig.uncached

    assert_not(config.enable_test_stars?)
    assert_equal({ "enable_test_stars" => false, "test_star_limit" => 7, "test_star_name" => "comet" }, config.plugin_settings)
    get_auth(admin_config_path(format: :json), @owner)

    assert_equal(7, response.parsed_body["test_star_limit"])
    assert_equal("comet", response.parsed_body["test_star_name"])
    assert_not_includes(response.parsed_body.keys, "plugin_settings")
  end

  should("be next to other options") do
    AdminConfig.define_option("test_star_color", type: :text, default: "", category: "Action Limits", after: %w[nonexistent test_star_shape post_vote_limit])
    AdminConfig.define_option("test_star_shape", type: :text, default: "", category: "Action Limits", before: "audio_track_per_post_limit")
    get_auth(admin_config_path, @owner)
    names = css_select("td label").pluck("for").map { |name| name.delete_prefix("config_") }

    assert_equal(%w[audio_track_per_day_limit test_star_shape test_star_color audio_track_per_post_limit], names.slice(names.index("audio_track_per_day_limit"), 4))
    # the category has to be the same
    AdminConfig.define_option("test_star_weight", type: :integer, default: 1, category: "Stars", after: "post_vote_limit")

    assert_equal(%i[enable_test_stars test_star_weight], AdminConfig::Fields.all_fields.select { |field| field.category == "Stars" }.map(&:attribute))
  end

  should("show which plugin they're from") do
    ENV["FENNEC_ADMIN_CONFIG_EXAMPLE_STAR_LIMIT"] = "9"
    get_auth(admin_config_path, @owner)
    labels = css_select("td:has(> .info)").to_h { |td| [td.at_css("label")["for"], td.at_css(".info").text] }

    assert_equal("Added by the Example Stars plugin", labels["config_enable_example_stars"])
    assert_equal("Added by the Example Stars plugin", labels["config_example_star_limit"])
    assert_not_includes(labels, "config_enable_favorites")
    # not defined by a plugin
    assert_not_includes(labels, "config_enable_test_stars")
    assert_equal(AdminConfig.plugin_options.values.count { |option| option.plugin && !option.bypass_for }, labels.size)
  ensure
    ENV.delete("FENNEC_ADMIN_CONFIG_EXAMPLE_STAR_LIMIT")
  end

  should("support bypass levels") do
    AdminConfig.define_option("test_star_daily", type: :integer, default: 5, bypass: User::Levels::JANITOR, category: "Action Limits")

    assert(AdminConfig.bypass?(:test_star_daily, create(:janitor_user)))
    assert_not(AdminConfig.bypass?(:test_star_daily, create(:user)))
    get_auth(admin_config_path, @owner)

    assert_select("[name='config[test_star_daily_bypass]']", count: 1)
    put_auth(admin_config_path, @owner, params: { config: { test_star_daily_bypass: User::Levels::ADMIN.to_s } })

    assert_not(AdminConfig.bypass?(:test_star_daily, create(:janitor_user)))
  end

  should("support objects") do
    assert_equal(10, AdminConfig.test_star_size[:max])
    get_auth(admin_config_path, @owner)

    assert_select("input[name='config[test_star_size][min]'][value='1']")
    put_auth(admin_config_path, @owner, params: { config: { test_star_size: { max: "20", min: "2" } } })

    assert_equal({ "max" => 20, "min" => 2 }, AdminConfig.uncached.test_star_size)
    ENV["FENNEC_ADMIN_CONFIG_TEST_STAR_SIZE"] = '{"max": 5}'

    assert_equal(5, AdminConfig.test_star_size[:max])
  ensure
    ENV.delete("FENNEC_ADMIN_CONFIG_TEST_STAR_SIZE")
  end

  should("support values for each level") do
    AdminConfig.define_option("test_star_total", type: :per_level, default: { "10" => 5, "40" => -1 })

    assert_equal(5, AdminConfig.get_user(:test_star_total, create(:user)))
    assert_equal(Float::INFINITY, AdminConfig.get_user(:test_star_total, @owner))
    get_auth(admin_config_path, @owner)

    assert_select("input[name='config[test_star_total][10]'][value='5']")
    put_auth(admin_config_path, @owner, params: { config: { test_star_total: { "10" => "7", "20" => "" } } })

    assert_equal({ "10" => 7 }, AdminConfig.uncached.test_star_total)
    ENV["FENNEC_ADMIN_CONFIG_TEST_STAR_TOTAL"] = '{"10": 3}'

    assert_equal(3, AdminConfig.get_user(:test_star_total, @owner))
  ensure
    ENV.delete("FENNEC_ADMIN_CONFIG_TEST_STAR_TOTAL")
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
