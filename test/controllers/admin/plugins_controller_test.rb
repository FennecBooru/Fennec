# frozen_string_literal: true

require("test_helper")

module Admin
  class PluginsControllerTest < ActionDispatch::IntegrationTest
    context("The admin plugins controller") do
      setup do
        @admin = create(:admin_user)
      end

      context("index action") do
        should("list the installed plugins") do
          get_auth(admin_plugins_path, @admin)

          assert_response(:success)
          rows = css_select("table tbody tr").map { |row| row.css("td").map { |td| td.text.squish } }

          assert_equal((Fennec::Plugin.installed + Fennec::Plugin.unloaded).size, rows.size)
          assert_includes(rows, ["Example Stars example", "Enabled", "1.0.0", "FennecBooru"])
        end

        should("show their statuses") do
          example = Fennec::Plugin.find("example")
          unloaded = Fennec::Plugin::Unloaded.new(example.root)
          { turned_off: "Turned off", partly_enabled: "Partly enabled Off: Example Stars", migrations_pending: "Migrations pending Run bin/rails plugins:migrate" }.each do |status, text|
            example.stubs(status: status, disabled_features: [Feature.find(:example_stars)])
            Fennec::Plugin.stubs(installed: [example], unloaded: [])
            get_auth(admin_plugins_path, @admin)

            assert_equal(["Example Stars example", text, "1.0.0", "FennecBooru"], css_select("table tbody td").map { |td| td.text.squish })
          end
          Fennec::Plugin.stubs(installed: [], unloaded: [unloaded])
          get_auth(admin_plugins_path, @admin)

          assert_equal(["Example Stars example", "Not loaded Left out by FENNEC_DISABLED_PLUGINS", "1.0.0", "FennecBooru"], css_select("table tbody td").map { |td| td.text.squish })
        end

        should("render for plugins without a version, and without plugins") do
          Fennec::Plugin.stubs(:unloaded).returns([])
          Fennec::Plugin.stubs(:installed).returns([Fennec::Plugin.new("bare", "/nonexistent") { authors("Someone", "Someone Else") }])
          get_auth(admin_plugins_path, @admin)

          assert_equal(["Bare bare", "Enabled", "Unknown", "Someone, Someone Else"], css_select("table tbody td").map { |td| td.text.squish })
          Fennec::Plugin.stubs(:installed).returns([])
          get_auth(admin_plugins_path, @admin)

          assert_response(:success)
          assert_select("table tbody tr", count: 0)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::ADMIN).get(admin_plugins_path)
          end
        end
      end
    end
  end
end
