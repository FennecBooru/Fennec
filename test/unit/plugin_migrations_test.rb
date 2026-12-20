# frozen_string_literal: true

require("test_helper")

class PluginMigrationsTest < ActiveSupport::TestCase
  VERSION = "20261213080000"

  setup do
    @plugin = Fennec::Plugin.find("example")
    @dir = Dir.mktmpdir
  end

  teardown { FileUtils.rm_rf(@dir) }

  def stub_fix(content, name: "9999_example")
    path = Pathname.new(@dir).join("#{name}.rb")
    path.write(content)
    YiffSpace::FixTracker.stubs(:fix_path).with(name).returns(path)
    YiffSpace::FixTracker.stubs(:pending).returns([name])
    path
  end

  def plan
    YiffSpace::MigrationSync.plan.map { |step| step.kind == :fix ? step.ref : step.ref.version.to_s }
  end

  should("be required by fixers") do
    path = stub_fix(%{requires_migration!("#{VERSION}", plugin: "example")\n})

    assert_equal("9999_example", YiffSpace::FixTracker.run!(path))
    @plugin.rollback
    error = assert_raises(YiffSpace::FixTracker::MigrationRequired) { YiffSpace::FixTracker.run!(path) }

    assert_match(/of the example plugin/, error.message)
    YiffSpace::FixTracker.running_migration(VERSION) { YiffSpace::FixTracker.run!(path) }
  end

  should("be run before the fixers that need them") do
    stub_fix(%{requires_migration!("#{VERSION}", plugin: "example")\n})

    assert_equal(%w[9999_example], plan)
    @plugin.rollback

    assert_equal([VERSION, "9999_example"], plan)
    YiffSpace::MigrationSync.apply(YiffSpace::MigrationSync.plan.first)

    assert_not(@plugin.pending_migrations?)
    assert_includes(ActiveRecord::Base.connection.tables, "example_stars")
    assert_not_includes(ActiveRecord::Base.connection_pool.schema_migration.versions, VERSION)
  end

  should("be ignored if the plugin isn't installed") do
    path = stub_fix(%{requires_migration!("123", plugin: "missing")\n})

    assert_equal(%w[9999_example], plan)
    assert_equal("9999_example", YiffSpace::FixTracker.run!(path))
  end

  should("have to exist") do
    stub_fix(%{requires_migration!("123", plugin: "example")\n})

    assert_raises(YiffSpace::MigrationSync::UnresolvableOrder) { plan }
  end

  should("be found with or without quotes") do
    ["123", '"123"', "'123'"].each do |version|
      stub_fix("requires_migration!(#{version})\n")

      assert_equal("123", YiffSpace::FixTracker.required_migration_for("9999_example"))
    end
    stub_fix("")

    assert_nil(YiffSpace::FixTracker.required_migration_for("9999_example"))
  end

  should("still work for core migrations") do
    path = stub_fix(%{requires_migration!("123")\n})

    assert_raises(YiffSpace::MigrationSync::UnresolvableOrder) { plan }
    assert_raises(YiffSpace::FixTracker::MigrationRequired) { YiffSpace::FixTracker.run!(path) }
  end

  should("wait for the plugins they're loaded after") do
    migration = Struct.new(:version, :filename)
    plugins = { "late" => [3, []], "early" => [1, %w[late]], "other" => [2, []] }.map do |name, (version, after)|
      stub(name: name, root: "/plugins/#{name}", tables: ["#{name}_things"], loaded_after: after, pending_migrations: [migration.new(version, "/plugins/#{name}/db/migrate/#{version}.rb")])
    end
    Fennec::Plugin.stubs(:installed).returns(plugins)

    assert_equal([2, 3, 1], YiffSpace::MigrationSync.pending_migrations.map(&:version))
    # they don't need to on sites where these were core tables
    ActiveRecord::Base.connection.stubs(:tables).returns(%w[late_things])

    assert_equal([1, 2, 3], YiffSpace::MigrationSync.pending_migrations.map(&:version))
  end
end
