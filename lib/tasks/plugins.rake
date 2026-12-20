# frozen_string_literal: true

namespace(:plugins) do
  desc("List the installed plugins")
  task(list: :environment) do
    Fennec::Plugin.installed.each { |plugin| puts("#{plugin.name}#{' (migrations pending)' if plugin.pending_migrations?}") }
  end

  desc("Run the migrations of every plugin")
  task(migrate: :environment) do
    Fennec::Plugin.migrate_all
    Fennec::Plugin.dump_all if ActiveRecord.dump_schema_after_migration
  end

  desc("Roll back a plugin's migrations")
  task(:rollback, %i[name steps] => :environment) do |_t, args|
    plugin = Fennec::Plugin.find(args[:name])
    plugin.rollback((args[:steps] || 1).to_i)
    plugin.dump_schema if ActiveRecord.dump_schema_after_migration
  end

  desc("Dump each plugin's tables to its db/structure.sql")
  task(dump: :environment) do
    Fennec::Plugin.dump_all
  end

  desc("Delete all of a plugin's data, run this before removing its folder")
  task(:uninstall, %i[name] => :environment) do |_t, args|
    Fennec::Plugin.find(args[:name]).uninstall
  end
end

# migrate_all already runs plugin migrations in order, this catches any it left
%w[db:migrate db:schema:load fixes:migrate_all].each do |name|
  next unless Rake::Task.task_defined?(name)
  Rake::Task[name].enhance { Rake::Task["plugins:migrate"].invoke }
end
