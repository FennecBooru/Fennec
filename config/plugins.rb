# frozen_string_literal: true

require("tsort")

module Fennec
  # Loads the plugins in plugins/<name>/, see plugins/README.md
  class Plugin
    # each plugin's versions are in a table named after it here
    MIGRATIONS_SCHEMA = "plugin_migrations"

    # Keeps each plugin's versions out of schema_migrations, so they aren't in structure.sql
    class SchemaMigration < ActiveRecord::SchemaMigration
      attr_reader(:table_name)

      def initialize(pool, table_name)
        @table_name = table_name
        super(pool)
      end
    end

    # A plugin left out by the environment variables. This is read from its plugin.rb, as running it would load the plugin
    class Unloaded
      attr_reader(:name)

      def initialize(root)
        @name = File.basename(root)
        @source = File.read("#{root}/plugin.rb")
      end

      def title
        values("title").first || name.titleize
      end

      def version
        values("version").first
      end

      def authors
        values("authors")
      end

      def tables
        values("tables")
      end

      def status
        :not_loaded
      end

      private

      def values(method)
        @source[/^\s*#{method}\(.*?\)$/m].to_s.scan(/(["'])(.*?)\1/).map(&:last)
      end
    end

    class << self
      def installed
        @installed ||= []
      end

      # every plugin there is, including ones that aren't loaded
      def available
        Dir[File.expand_path("../plugins/*/plugin.rb", __dir__)].map { |file| File.dirname(file) }
      end

      def directories
        dirs = available.select { |dir| enabled?(File.basename(dir)) }
        # this one is for testing that plugins work
        dirs += Dir[File.expand_path("../test/plugins/*", __dir__)] if Rails.env.test?
        dirs
      end

      # FENNEC_ENABLED_PLUGINS only loads the plugins in it, or none of them if it's "none". FENNEC_DISABLED_PLUGINS loads everything else and is ignored if both are set
      def enabled?(name)
        return false if ENV["FENNEC_ENABLED_PLUGINS"] == "none"
        enabled = env_list("FENNEC_ENABLED_PLUGINS")
        return enabled.include?(name) if enabled.any?
        env_list("FENNEC_DISABLED_PLUGINS").exclude?(name)
      end

      def env_list(variable)
        names = ENV.fetch(variable, "").split(/[\s,]+/).compact_blank
        unknown = names - available.map { |dir| File.basename(dir) }
        raise(ArgumentError, "Unknown #{'plugin'.pluralize(unknown.size)} in #{variable}: #{unknown.join(', ')}") if unknown.any?
        names
      end

      def load_all
        directories.each do |dir|
          before = installed.size
          require("#{dir}/plugin")
          name = File.basename(dir)
          raise("#{dir}/plugin.rb must define the #{name} plugin") unless installed.size == before + 1 && installed.last.name == name
        end
        sort_installed
        exclude_from_schema
      end

      # puts plugins after the ones they're loaded after
      def sort_installed
        installed.each do |plugin|
          missing = plugin.dependencies.reject { |name| installed?(name) }
          raise("The #{plugin.name} plugin needs the #{missing.to_sentence} #{'plugin'.pluralize(missing.size)}") if missing.any?
        end
        children = ->(plugin, &block) { installed.select { |other| plugin.loaded_after.include?(other.name) }.each(&block) }
        @installed = TSort.tsort(installed.method(:each), children)
      end

      # ignored tables still have their sequences dumped
      def exclude_from_schema
        tables = (installed + unloaded).flat_map(&:tables)
        ActiveRecord::SchemaDumper.ignore_tables += tables
        tasks = ActiveRecord::Tasks::DatabaseTasks
        tasks.structure_dump_flags = Array(tasks.structure_dump_flags) + ["--exclude-schema=#{MIGRATIONS_SCHEMA}"] + tables.map { |table| "--exclude-table=#{table}_id_seq" }
      end

      # pg_dump can't leave out functions, so the ones only used by triggers on plugin tables are taken out of the dump after
      def remove_functions_from_dump(filename)
        names = plugin_trigger_functions
        return if names.empty? || !File.exist?(filename)
        sql = File.read(filename)
        names.each { |name| sql = sql.gsub(/^--\n-- Name: (?:FUNCTION )?#{Regexp.escape(name)}\(.*?\n(?=--\n-- Name: |\z)/m, "") }
        File.write(filename, sql)
      end

      def plugin_trigger_functions
        tables = (installed + unloaded).flat_map(&:tables)
        return [] if tables.empty?
        conn = ActiveRecord::Base.connection
        conn.select_values(<<~SQL.squish)
          SELECT pg_proc.proname FROM pg_trigger
          JOIN pg_proc ON pg_proc.oid = pg_trigger.tgfoid
          JOIN pg_class ON pg_class.oid = pg_trigger.tgrelid
          WHERE NOT pg_trigger.tgisinternal
          GROUP BY pg_proc.proname
          HAVING bool_and(pg_class.relname IN (#{tables.map { |table| conn.quote(table) }.join(', ')}))
        SQL
      end

      # their tables can still be in the database
      def unloaded
        (available - directories).map { |dir| Unloaded.new(dir) }
      end

      # called by the plugin's plugin.rb
      def define(name, &)
        raise(ArgumentError, "Invalid plugin name: #{name}") unless name.match?(/\A[a-z][a-z0-9_]*\z/)
        raise(ArgumentError, "Plugin already defined: #{name}") if installed.any? { |plugin| plugin.name == name }
        installed << new(name, File.dirname(caller_locations(1, 1).first.absolute_path), &)
      end

      # this can be called again without the code being reloaded, when everything is still registered
      def register_all
        return if @registered_with.equal?(Feature)
        @registered_with = Feature
        installed.each(&:run_register)
      end

      # the plugin that's being registered
      attr_reader(:current)

      def registering(plugin)
        @current = plugin
        yield
      ensure
        @current = nil
      end

      def migrate_all
        installed.each(&:migrate)
      end

      def dump_all
        installed.each(&:dump_schema)
      end

      def installed?(name)
        installed.any? { |plugin| plugin.name == name }
      end

      def find(name)
        installed.find { |plugin| plugin.name == name } || raise(ArgumentError, "Unknown plugin: #{name}")
      end
    end

    attr_reader(:name, :root, :engine, :dependencies, :loaded_after)

    def initialize(name, root, &)
      @name = name
      @root = root
      @tables = []
      @authors = []
      @dependencies = []
      @loaded_after = []
      instance_eval(&)
      raise(ArgumentError, "The #{name} plugin has to list its authors in plugin.rb") if authors.empty?
      @engine = create_engine
    end

    # The block adds the plugin to the registries (Feature, AdminConfig, SiteMap, etc.), and runs again when code is reloaded
    def register(&block)
      @register = block
    end

    # what it's called on pages, for when the folder's name doesn't look right
    def title(value = nil)
      @title = value if value
      @title || name.titleize
    end

    def authors(*names)
      @authors = names if names.any?
      @authors
    end

    def version(value = nil)
      @version = value if value
      @version
    end

    # for plugins whose name shouldn't be sent in UsageReport
    def hide_from_usage_reports
      @hidden_from_usage_reports = true
    end

    def hidden_from_usage_reports?
      @hidden_from_usage_reports || Fennec.config.usage_reports.hidden_plugins.include?(name)
    end

    # every table the plugin creates, they're left out of the core schema files
    def tables(*names)
      @tables = names.map(&:to_s) if names.any?
      @tables
    end

    # plugins this one doesn't work without
    def depends_on(*names)
      @dependencies += names
      load_after(*names)
    end

    # plugins this one adds something to, if they're there
    def load_after(*names)
      @loaded_after += names
    end

    # everything it adds that can be turned off in the admin config
    def features
      Feature.definitions.select { |feature| AdminConfig.plugin_options[feature.column.to_s]&.plugin.equal?(self) }
    end

    def status
      return :migrations_pending if pending_migrations?
      disabled = disabled_features
      return :enabled if disabled.empty?
      disabled.size == features.size ? :turned_off : :partly_enabled
    end

    def disabled_features
      features.reject { |feature| Feature.enabled?(feature.name) }
    end

    def run_register
      self.class.registering(self) { @register&.call }
    end

    def routes_file
      file = "#{root}/config/routes.rb"
      file if File.exist?(file)
    end

    # with a version only that migration is run
    def migrate(version = nil)
      connection.create_schema(MIGRATIONS_SCHEMA, if_not_exists: true)
      before = connection.tables
      version ? migration_context.up(version) { |migration| migration.version == version } : migration_context.migrate
      undeclared = connection.tables - before - tables
      raise("The #{name} plugin has to list its tables in plugin.rb: #{undeclared.join(', ')}") if undeclared.any?
    end

    def rollback(steps = 1)
      migration_context.rollback(steps)
    end

    # db/structure.sql in its folder, like the core one with only its tables. it's for reading, the migrations are what's run
    def dump_schema
      existing = tables.select { |table| connection.table_exists?(table) }
      filename = "#{root}/db/structure.sql"
      return FileUtils.rm_f(filename) if existing.empty?

      tasks = ActiveRecord::Tasks::DatabaseTasks
      ignored = ActiveRecord::SchemaDumper.ignore_tables
      flags = tasks.structure_dump_flags
      begin
        # the plugin's tables are normally ignored
        ActiveRecord::SchemaDumper.ignore_tables = []
        tasks.structure_dump_flags = existing.flat_map { |table| ["-t", table, "-t", "#{table}_id_seq"] }
        tasks.structure_dump(ActiveRecord::Base.connection_db_config, filename)
      ensure
        ActiveRecord::SchemaDumper.ignore_tables = ignored
        tasks.structure_dump_flags = flags
      end

      sql = File.read(filename)
      functions = trigger_functions(existing).map { |name, definition| "--\n-- Name: #{name}(); Type: FUNCTION; Schema: public; Owner: -\n--\n\n#{definition.strip};\n\n\n" }
      sql.sub!(/^--\n-- Name: /) { "#{functions.join}#{$&}" } if functions.any?
      versions = migration_context.get_all_versions.sort.reverse
      sql << %(INSERT INTO #{connection.quote_table_name(migrations_table)} (version) VALUES\n#{versions.map { |version| "('#{version}')" }.join(",\n")};\n\n) if versions.any?
      File.write(filename, sql)
    end

    # drops everything the migrations added, for before the plugin is removed
    def uninstall
      migration_context.down(0)
      connection.drop_table(migrations_table, if_exists: true)
    end

    def pending_migrations?
      migration_context.needs_migration?
    end

    def pending_migrations
      applied = migration_context.get_all_versions
      migration_context.migrations.reject { |migration| applied.include?(migration.version) }
    end

    def migration_applied?(version)
      migration_context.get_all_versions.include?(version.to_i)
    end

    def migration_exists?(version)
      migration_context.migrations.any? { |migration| migration.version == version.to_i }
    end

    private

    def connection
      ActiveRecord::Base.connection
    end

    def migrations_table
      "#{MIGRATIONS_SCHEMA}.#{name}"
    end

    # [name, definition] of the functions used by triggers on the tables
    def trigger_functions(tables)
      connection.select_rows(<<~SQL.squish)
        SELECT DISTINCT pg_proc.proname, pg_get_functiondef(pg_proc.oid) FROM pg_trigger
        JOIN pg_proc ON pg_proc.oid = pg_trigger.tgfoid
        JOIN pg_class ON pg_class.oid = pg_trigger.tgrelid
        WHERE NOT pg_trigger.tgisinternal AND pg_class.relname IN (#{tables.map { |table| connection.quote(table) }.join(', ')})
        ORDER BY pg_proc.proname
      SQL
    end

    def migration_context
      ActiveRecord::MigrationContext.new(["#{root}/db/migrate"], SchemaMigration.new(ActiveRecord::Base.connection_pool, migrations_table))
    end

    # this is what loads the plugin's app folder, views, locales, initializers, and rake tasks
    def create_engine
      plugin_root = Pathname.new(root)
      engine = Class.new(Rails::Engine) do
        define_singleton_method(:find_root) { |_from| plugin_root }
      end
      Engines.const_set(name.camelize, engine)
      # drawn in the app's routes instead, as nothing after its catch-all route would match
      engine.config.paths["config/routes.rb"] = []
      engine
    end

    module Engines; end
  end
end

Fennec::Plugin.load_all
