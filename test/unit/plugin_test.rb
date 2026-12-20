# frozen_string_literal: true

require("test_helper")

class PluginTest < ActionDispatch::IntegrationTest
  def assert_loaded(names, enabled: nil, disabled: nil)
    ENV["FENNEC_ENABLED_PLUGINS"] = enabled
    ENV["FENNEC_DISABLED_PLUGINS"] = disabled

    assert_same_elements([*names, "example"], Fennec::Plugin.directories.map { |dir| File.basename(dir) })
  end

  context("Plugins") do
    setup do
      @plugin = Fennec::Plugin.find("example")
    end

    should("not be in the core schema") do
      stream = StringIO.new
      ActiveRecord::SchemaDumper.dump(ActiveRecord::Base.connection_pool, stream)

      assert_includes(ActiveRecord::Base.connection.tables, "example_stars")
      assert(ActiveRecord::Base.connection.table_exists?("plugin_migrations.example"))
      assert_not_includes(stream.string, "example")
      Tempfile.create(["plugin_test_structure", ".sql"]) do |file|
        ActiveRecord::Tasks::DatabaseTasks.structure_dump(ActiveRecord::Base.connection_db_config, file.path)
        structure = File.read(file.path)

        assert_includes(structure, "CREATE TABLE public.posts")
        assert_not_includes(structure, "example")
      end
      assert_not_includes(ActiveRecord::Base.connection_pool.schema_migration.versions, "20261213080000")
    end

    should("be able to remove and add their tables") do
      @plugin.uninstall

      assert_empty(ActiveRecord::Base.connection.tables.grep(/example/))
      assert_predicate(@plugin, :pending_migrations?)
      @plugin.migrate

      assert_includes(ActiveRecord::Base.connection.tables, "example_stars")
      assert_not(@plugin.pending_migrations?)
    end

    should("have to declare their tables") do
      @plugin.uninstall
      @plugin.stubs(:tables).returns([])

      assert_raises(RuntimeError) { @plugin.migrate }
    end

    should("only register once until the code is reloaded") do
      @plugin.expects(:run_register).never
      Rails.application.reloader.prepare!
    end

    should("be loaded after the ones they use") do
      installed = Fennec::Plugin.installed
      plugins = [["one", %w[two three]], ["two", %w[three]], ["three", %w[missing]]].map do |name, after|
        Fennec::Plugin.new("ordertest_#{name}", "/nonexistent") do
          authors("Someone")
          load_after(*after.map { |other| "ordertest_#{other}" })
        end
      end
      Fennec::Plugin.instance_variable_set(:@installed, plugins)
      Fennec::Plugin.sort_installed

      assert_equal(%w[ordertest_three ordertest_two ordertest_one], Fennec::Plugin.installed.map(&:name))
      plugins.first.depends_on("ordertest_missing")

      assert_raises(RuntimeError) { Fennec::Plugin.sort_installed }
    ensure
      Fennec::Plugin.instance_variable_set(:@installed, installed)
    end

    context("chosen with environment variables") do
      setup do
        @env = ENV.to_h.slice("FENNEC_ENABLED_PLUGINS", "FENNEC_DISABLED_PLUGINS")
        @env.each_key { |name| ENV.delete(name) }
        # plugins/ is empty in the repository, so these stand in for some
        @dir = Dir.mktmpdir
        @all = %w[mascots notes stars]
        @all.each do |name|
          FileUtils.mkdir_p("#{@dir}/#{name}")
          File.write("#{@dir}/#{name}/plugin.rb", <<~RUBY)
            Fennec::Plugin.define("#{name}") do
              title("The #{name.titleize}")
              authors("Someone", "Someone Else")
              version("2.0.0")
              tables("#{name}", "#{name}_versions")
            end
          RUBY
        end
        Fennec::Plugin.stubs(:available).returns(@all.map { |name| "#{@dir}/#{name}" })
      end

      teardown do
        FileUtils.rm_rf(@dir)
        %w[FENNEC_ENABLED_PLUGINS FENNEC_DISABLED_PLUGINS].each { |name| ENV[name] = @env[name] }
      end

      should("all be loaded if there's nothing set") do
        assert_loaded(@all)
        assert_loaded(@all, enabled: "", disabled: " ")
        assert_empty(Fennec::Plugin.unloaded)
      end

      should("only be loaded if they're in the enabled ones") do
        assert_loaded(%w[mascots notes], enabled: "mascots, notes")
        assert_loaded(%w[mascots notes], enabled: "mascots,notes", disabled: "notes")
      end

      should("not be loaded if none are enabled") do
        assert_loaded([], enabled: "none")
        assert_same_elements(@all, Fennec::Plugin.unloaded.map(&:name))
      end

      should("not be loaded if they're in the disabled ones") do
        assert_loaded(@all - %w[mascots notes], disabled: "mascots,notes")
      end

      should("have to exist") do
        ENV["FENNEC_DISABLED_PLUGINS"] = "notes,missing"
        error = assert_raises(ArgumentError) { Fennec::Plugin.directories }

        assert_equal("Unknown plugin in FENNEC_DISABLED_PLUGINS: missing", error.message)
      end

      should("still have their details when they aren't loaded") do
        ENV["FENNEC_DISABLED_PLUGINS"] = "notes"
        unloaded = Fennec::Plugin.unloaded.sole

        assert_equal("notes", unloaded.name)
        assert_equal("The Notes", unloaded.title)
        assert_equal("2.0.0", unloaded.version)
        assert_equal(["Someone", "Someone Else"], unloaded.authors)
        assert_equal(%w[notes notes_versions], unloaded.tables)
      end
    end

    should("have a status") do
      assert_equal(:enabled, @plugin.status)
      stub_admin_config(:enable_example_stars, false)

      assert_equal(:turned_off, @plugin.status)
      @plugin.stubs(:features).returns([Feature.find(:example_stars), Feature.find(:favorites)])

      assert_equal(:partly_enabled, @plugin.status)
      assert_equal(%i[example_stars], @plugin.disabled_features.map(&:name))
      @plugin.stubs(:pending_migrations?).returns(true)

      assert_equal(:migrations_pending, @plugin.status)
    end

    should("have a title") do
      assert_equal("Example Stars", @plugin.title)
      assert_equal("Some Plugin", Fennec::Plugin.new("some_plugin", "/nonexistent") { authors("Someone") }.title)
    end

    should("have authors and a version") do
      assert_equal(%w[FennecBooru], @plugin.authors)
      assert_equal("1.0.0", @plugin.version)
      assert_raises(ArgumentError) { Fennec::Plugin.new("some_plugin", "/nonexistent") { version("1.0.0") } }
    end

    should("need a valid, unused name") do
      assert_raises(ArgumentError) { Fennec::Plugin.define("example") { nil } }
      assert_raises(ArgumentError) { Fennec::Plugin.define("Bad-Name") { nil } }
      assert_raises(ArgumentError) { Fennec::Plugin.find("nonexistent") }
    end
  end

  context("Records for a plugin that was removed") do
    setup do
      @admin = create(:owner_user)
      ModAction.log!(@admin, :removed_thing_create, nil, reason: "abc")
      ModAction.last.update_columns(subject_type: "RemovedThing", subject_id: 1)
      DtextLink.insert_all!([{ model_type: "RemovedThing", model_id: 1, link_type: 0, link_target: "something" }])
    end

    should("still be shown") do
      assert_operator(DtextLink.where(model_type: "RemovedThing").count, :>, 0)
      [mod_actions_path, dtext_links_path].each do |path|
        get_auth(path, @admin)

        assert_response(:success, path)
      end
      [mod_actions_path(format: :json), dtext_links_path(format: :json)].each do |path|
        get_auth(path, @admin)

        assert_response(:success, path)
      end
    end
  end
end
