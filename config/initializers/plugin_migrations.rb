# frozen_string_literal: true

# Lets fixers require plugin migrations, and has fixes:migrate_all run them in order with everything else
module PluginMigrations
  module FixTracker
    PATTERN = /^\s*(?:YiffSpace::FixTracker\.)?requires_migration!\(\s*["']?(\d+)["']?(?:,\s*plugin:\s*["'](\w+)["'])?\s*\)/

    # does nothing if the plugin isn't installed
    def requires_migration!(version, plugin: nil)
      return super(version) if plugin.nil?
      return if !Fennec::Plugin.installed?(plugin) || migration_running?(version) || Fennec::Plugin.find(plugin).migration_applied?(version)
      raise(YiffSpace::FixTracker::MigrationRequired, "migration #{version} of the #{plugin} plugin must be applied before this fix can run")
    end

    # this is read from the file to order migrate_all, the original only finds versions in quotes
    def required_migration_for(name)
      version, plugin = fix_path(name)&.read.to_s.match(PATTERN)&.captures
      version if plugin.nil? || Fennec::Plugin.installed?(plugin)
    end
  end

  module MigrationSync
    def pending_migrations
      # any with the same version are left for plugins:migrate, which runs after
      remaining = (super + Fennec::Plugin.installed.flat_map(&:pending_migrations)).uniq(&:version).sort_by(&:version)
      ordered = []
      tables = ActiveRecord::Base.connection.tables
      new_plugins = Fennec::Plugin.installed.reject { |plugin| (plugin.tables - tables).empty? }.map(&:name)
      until remaining.empty?
        names = remaining.filter_map { |migration| plugin_for(migration)&.name } & new_plugins
        # plugins wait for the ones they're loaded after, if those don't have their tables yet
        index = remaining.index { |migration| !plugin_for(migration)&.loaded_after&.intersect?(names) }
        ordered << remaining.delete_at(index)
      end
      ordered
    end

    def migration_exists?(version)
      super || Fennec::Plugin.installed.any? { |plugin| plugin.migration_exists?(version) }
    end

    def apply(step)
      plugin = plugin_for(step.ref) if step.kind == :migration
      plugin ? plugin.migrate(step.ref.version) : super
    end

    def plugin_for(migration)
      Fennec::Plugin.installed.find { |plugin| migration.filename.start_with?("#{plugin.root}/") }
    end
  end
end

YiffSpace::FixTracker.singleton_class.prepend(PluginMigrations::FixTracker)
YiffSpace::MigrationSync.singleton_class.prepend(PluginMigrations::MigrationSync)
